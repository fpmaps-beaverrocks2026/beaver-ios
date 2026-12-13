import { applicationDefault, initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { hasObjectionableContent } from "./content.js";

const [command, value] = process.argv.slice(2);
const reviewIDPattern = /^(?:[\w-]{1,128}_\d{1,16}|[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})$/u;
const projectId = process.env.GOOGLE_CLOUD_PROJECT || process.env.GCLOUD_PROJECT;
if (!projectId || (!["list", "audit", "block"].includes(command)
    && (!["dismiss", "hide", "release"].includes(command) || !reviewIDPattern.test(value ?? "")))
    || (command === "block" && !/^[\w-]{1,128}$/u.test(value ?? ""))
    || (command === "audit" && value && value !== "--apply")) {
  console.error("Set GOOGLE_CLOUD_PROJECT. Commands: list | audit [--apply] | dismiss <reviewID> | hide <reviewID> | release <reviewID> | block <authorUID>");
  process.exit(1);
}

initializeApp({ credential: applicationDefault(), projectId });
const db = getFirestore();
const reviews = db.collection("boothReviews");
const reports = db.collection("boothReviewReports");
const holds = db.collection("boothReviewHolds");
const accounts = db.collection("boothReviewAccounts");

async function removeReview(ref, check = () => true) {
  return db.runTransaction(async (transaction) => {
    const review = await transaction.get(ref);
    if (!review.exists || !check(review)) return false;
    const authorUID = review.get("authorUID");
    if (typeof authorUID === "string") {
      const account = await transaction.get(accounts.doc(authorUID));
      if (!account.get("deleting")) {
        transaction.set(holds.doc(ref.id), {
          authorUID, review: review.data(), hiddenAt: FieldValue.serverTimestamp(),
        });
      }
    }
    transaction.delete(ref);
    return true;
  });
}

async function closeReports(field, key, status) {
  while (true) {
    const page = await reports.where(field, "==", key).where("status", "==", "open").limit(400).get();
    if (page.empty) return;
    const batch = db.batch();
    for (const document of page.docs) {
      batch.update(document.ref, { status, handledAt: FieldValue.serverTimestamp() });
    }
    await batch.commit();
  }
}

if (command === "list") {
  const open = await reports.where("status", "==", "open").limit(100).get();
  for (const report of open.docs) {
    const { reviewID, reason, authorUID, reportedText, reportedAuthorName, createdAt } = report.data();
    const review = await reviews.doc(reviewID).get();
    console.log(JSON.stringify({
      reviewID, reason, authorUID, createdAt: createdAt.toDate(),
      reportedText, reportedAuthorName, currentText: review.get("text"), currentAuthorName: review.get("authorName"),
    }));
  }
  console.log(`${open.size} open report(s)`);
} else if (command === "audit") {
  let flagged = 0;
  const matches = (review) => hasObjectionableContent(review.get("text"), review.get("authorName") ?? "");
  for await (const review of reviews.stream()) {
    if (!matches(review)) continue;
    if (value === "--apply" && !(await removeReview(review.ref, matches))) continue;
    console.log(review.id);
    flagged += 1;
  }
  console.log(`${flagged} review(s) ${value === "--apply" ? "removed" : "flagged"}`);
} else if (command === "block") {
  await db.runTransaction(async (transaction) => {
    const ref = accounts.doc(value);
    const account = await transaction.get(ref);
    if (!account.get("deleting")) transaction.set(ref, { publishingBlocked: true }, { merge: true });
  });
  for await (const review of reviews.where("authorUID", "==", value).stream()) {
    await removeReview(review.ref);
  }
  await closeReports("authorUID", value, "authorBlocked");
  console.log(`Blocked ${value}`);
} else if (command === "release") {
  await holds.doc(value).delete();
  console.log(`Released ${value} for future publishing.`);
} else {
  if (command === "hide") await removeReview(reviews.doc(value));
  await closeReports("reviewID", value, command === "hide" ? "removed" : "dismissed");
  console.log(`Handled reports for ${value}`);
}
