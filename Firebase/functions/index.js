import { createHash } from "node:crypto";
import { initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { hasObjectionableContent } from "./content.js";

initializeApp();
const db = getFirestore();
const auth = getAuth();
const options = { region: "asia-northeast3" };
const reasons = new Set(["abuse", "inappropriate", "personalInformation", "spam", "other"]);
const reviewTags = new Set(["fun", "graphics", "sound", "controls", "story", "originality"]);
const accounts = db.collection("boothReviewAccounts");
const reviews = db.collection("boothReviews");
const holds = db.collection("boothReviewHolds");
const reports = db.collection("boothReviewReports");

function caller(request) {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError("unauthenticated", "Sign in to continue.");
  return uid;
}

async function requireExistingAccount(uid) {
  try {
    await auth.getUser(uid);
  } catch (error) {
    if (error.code === "auth/user-not-found") {
      throw new HttpsError("unauthenticated", "This account has been deleted.");
    }
    throw error;
  }
}

function reviewFrom(data) {
  const { gameNo, score, tags, monitorConsent, text, authorName } = data ?? {};
  if (!Number.isSafeInteger(gameNo) || gameNo < 1
      || !Number.isInteger(score) || score < 0 || score > 100
      || !Array.isArray(tags) || tags.length > reviewTags.size
      || tags.some((tag) => !reviewTags.has(tag)) || new Set(tags).size !== tags.length
      || typeof text !== "string" || !text.trim() || Buffer.byteLength(text) > 4096
      || typeof authorName !== "string" || Buffer.byteLength(authorName) > 1024
      || typeof monitorConsent !== "boolean") {
    throw new HttpsError("invalid-argument", "Invalid review.");
  }
  return { gameNo, score, tags, monitorConsent, text: text.trim(), authorName: authorName.trim() };
}

function validatePublishing(account, hold) {
  if (account.get("deleting") || account.get("publishingBlocked") || hold.exists) {
    throw new HttpsError("permission-denied", "Publishing is unavailable for this review or account.");
  }
}

export const publishBoothReview = onCall(options, async (request) => {
  const uid = caller(request);
  const review = reviewFrom(request.data);
  if (hasObjectionableContent(review.text, review.authorName)) {
    throw new HttpsError("failed-precondition", "Edit this review before publishing.", { reason: "CONTENT_REJECTED" });
  }

  const ref = reviews.doc(`${uid}_${review.gameNo}`);
  await db.runTransaction(async (transaction) => {
    const [account, hold] = await transaction.getAll(accounts.doc(uid), holds.doc(ref.id));
    validatePublishing(account, hold);
    await requireExistingAccount(uid);
    transaction.set(ref, { ...review, authorUID: uid, updatedAt: FieldValue.serverTimestamp() });
  });
  return { documentPath: ref.path };
});

export const deleteBoothReview = onCall(options, async (request) => {
  const uid = caller(request);
  const { gameNo } = request.data ?? {};
  if (!Number.isSafeInteger(gameNo) || gameNo < 1) {
    throw new HttpsError("invalid-argument", "Invalid booth number.");
  }

  const reviewRef = reviews.doc(`${uid}_${gameNo}`);
  const holdRef = holds.doc(reviewRef.id);
  await db.runTransaction(async (transaction) => {
    const [account, review, hold] = await transaction.getAll(accounts.doc(uid), reviewRef, holdRef);
    await requireExistingAccount(uid);
    if (account.get("deleting")) {
      throw new HttpsError("failed-precondition", "Account deletion is in progress.");
    }
    if ((review.exists && (review.get("authorUID") !== uid || review.get("gameNo") !== gameNo))
        || (hold.exists && hold.get("authorUID") !== uid)) {
      throw new HttpsError("permission-denied", "Only the author can delete this review.");
    }
    if (review.exists) transaction.delete(reviewRef);
    if (hold.exists && hold.get("review")) {
      // Remove the saved review without lifting the operator's publishing hold.
      transaction.update(holdRef, { review: FieldValue.delete() });
    }
  });
  return { deleted: true };
});

export const reportBoothReview = onCall(options, async (request) => {
  const uid = caller(request);
  const { reviewID, reason } = request.data ?? {};
  if (typeof reviewID !== "string" || !/^[\w-]{1,128}_\d{1,16}$/u.test(reviewID) || !reasons.has(reason)) {
    throw new HttpsError("invalid-argument", "Invalid review report.");
  }
  await db.runTransaction(async (transaction) => {
    const review = await transaction.get(reviews.doc(reviewID));
    if (!review.exists) throw new HttpsError("not-found", "This review is no longer available.");
    const authorUID = review.get("authorUID");
    if (authorUID === uid) throw new HttpsError("invalid-argument", "You cannot report your own review.");
    const updatedAt = review.get("updatedAt");
    const reportID = createHash("sha256").update(
      JSON.stringify([uid, reviewID, updatedAt?.seconds, updatedAt?.nanoseconds])
    ).digest("hex");
    const [existing, reporter, author] = await transaction.getAll(
      reports.doc(reportID), accounts.doc(uid), accounts.doc(authorUID)
    );
    if (existing.exists) return;
    if (reporter.get("deleting") || author.get("deleting")) {
      throw new HttpsError("failed-precondition", "This review is no longer available.");
    }
    await requireExistingAccount(uid);
    transaction.create(reports.doc(reportID), {
      reviewID, authorUID, reporterUID: uid, reason, status: "open",
      reportedText: review.get("text") ?? "",
      reportedAuthorName: review.get("authorName") ?? "",
      createdAt: FieldValue.serverTimestamp(),
    });
  });
  return { accepted: true };
});

async function deleteMatching(collection, field, uid) {
  while (true) {
    const page = await collection.where(field, "==", uid).limit(400).get();
    if (page.empty) return;
    const batch = db.batch();
    for (const document of page.docs) batch.delete(document.ref);
    await batch.commit();
  }
}

export const deleteBoothReviewAccount = onCall({ ...options, timeoutSeconds: 120 }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid || request.auth.token.firebase?.sign_in_provider !== "anonymous") {
    throw new HttpsError("permission-denied", "An anonymous account is required.");
  }
  const account = accounts.doc(uid);
  await account.set({ deleting: true }, { merge: true });
  // The account flag stops new reviews and reports before any public data disappears.
  await deleteMatching(reviews, "authorUID", uid);
  await deleteMatching(holds, "authorUID", uid);
  await deleteMatching(reports, "authorUID", uid);
  await deleteMatching(reports, "reporterUID", uid);
  try {
    await auth.deleteUser(uid);
  } catch (error) {
    if (error.code !== "auth/user-not-found") throw error;
  }
  await account.delete();
  return { deleted: true };
});
