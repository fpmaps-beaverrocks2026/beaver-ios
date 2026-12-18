import assert from "node:assert/strict";
import { createHash, randomBytes, randomUUID } from "node:crypto";
import { readFileSync } from "node:fs";
import { after, before, beforeEach, test } from "node:test";
import { assertFails, assertSucceeds, initializeTestEnvironment } from "@firebase/rules-unit-testing";
import {
  collection, doc, getCountFromServer, getDoc, getDocs, limit, query, serverTimestamp, setDoc, Timestamp, writeBatch,
} from "firebase/firestore";

let env;
before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-beaverrocks-reviews",
    firestore: { rules: readFileSync(new URL("../firestore.rules", import.meta.url), "utf8") },
  });
});
beforeEach(async () => env.clearFirestore());
after(async () => env?.cleanup());

const newKey = () => randomBytes(32).toString("base64url");
const hash = (key) => createHash("sha256").update(key, "utf8").digest("hex");
const reviewRef = (db, id) => doc(db, "boothReviews", id);
const keyRef = (db, id) => doc(db, "boothReviewEditKeys", id);
const deviceID = "device-1";

function reviewData(key, fields = {}) {
  return {
    authorUID: deviceID,
    gameNo: 42,
    score: 80,
    text: "인상적인 퍼즐이었어요.",
    tags: ["fun"],
    updatedAt: serverTimestamp(),
    authorName: "비버",
    monitorConsent: true,
    editKeyHash: hash(key),
    ...fields,
  };
}

function putReview(db, id, key, fields) {
  const batch = writeBatch(db);
  batch.set(keyRef(db, id), { key, submittedAt: serverTimestamp() });
  batch.set(reviewRef(db, id), reviewData(key, fields));
  return batch.commit();
}

function removeReview(db, id, key) {
  const batch = writeBatch(db);
  batch.set(keyRef(db, id), { key, submittedAt: serverTimestamp() });
  batch.delete(reviewRef(db, id));
  return batch.commit();
}

test("anyone can count reviews up to the list limit", async () => {
  const db = env.unauthenticatedContext().firestore();
  for (let i = 0; i < 3; i += 1) await assertSucceeds(putReview(db, randomUUID(), newKey(), { gameNo: 42 + i }));
  const counted = await assertSucceeds(getCountFromServer(query(collection(db, "boothReviews"), limit(1000))));
  assert.equal(counted.data().count, 3);
  await assertFails(getCountFromServer(collection(db, "boothReviews")));
  await assertFails(getDocs(query(collection(db, "boothReviews"), limit(1001))));
  await assertFails(getDocs(collection(db, "boothReviews")));
});

test("unauthenticated create, read, retry, update and delete", async () => {
  const db = env.unauthenticatedContext().firestore();
  const id = randomUUID();
  const key = newKey();
  await assertSucceeds(putReview(db, id, key));
  await assertSucceeds(putReview(db, id, key));
  const page = await assertSucceeds(getDocs(query(collection(db, "boothReviews"), limit(20))));
  assert.deepEqual(page.docs.map((snapshot) => snapshot.id), [id]);
  await assertSucceeds(putReview(db, id, key, { text: "두 번째 플레이도 즐거웠어요." }));
  const review = await assertSucceeds(getDoc(reviewRef(db, id)));
  assert.equal(review.get("text"), "두 번째 플레이도 즐거웠어요.");
  assert.equal(review.get("editKeyHash"), hash(key));
  assert.equal(review.get("key"), undefined);
  await assertSucceeds(removeReview(db, id, key));
  assert.equal((await getDoc(reviewRef(db, id))).exists(), false);
  await assertFails(putReview(db, id, newKey()));
});

test("rejects wrong keys and requests relying on a previously stored proof", async () => {
  const db = env.unauthenticatedContext().firestore();
  const id = randomUUID();
  const key = newKey();
  const wrongKey = newKey();
  await assertFails(setDoc(reviewRef(db, id), reviewData(key)));
  await assertSucceeds(putReview(db, id, key));
  await assertFails(putReview(db, id, wrongKey, { editKeyHash: hash(key) }));
  await assertFails(removeReview(db, id, wrongKey));
  await assertFails(setDoc(reviewRef(db, id), reviewData(key, { score: 100 })));
  const batch = writeBatch(db);
  batch.delete(reviewRef(db, id));
  await assertFails(batch.commit());
  assert.equal((await getDoc(reviewRef(db, id))).get("score"), 80);
});

test("edit proof get and list are denied with or without auth", async () => {
  const id = randomUUID();
  const db = env.unauthenticatedContext().firestore();
  await assertSucceeds(putReview(db, id, newKey()));
  for (const client of [db, env.authenticatedContext(deviceID).firestore()]) {
    await assertFails(getDoc(keyRef(client, id)));
    await assertFails(getDocs(query(collection(client, "boothReviewEditKeys"), limit(20))));
  }
});

test("editKeyHash, authorUID and gameNo cannot change", async () => {
  const db = env.unauthenticatedContext().firestore();
  const id = randomUUID();
  const key = newKey();
  await assertSucceeds(putReview(db, id, key));
  await assertFails(putReview(db, id, newKey()));
  await assertFails(putReview(db, id, key, { authorUID: "different-device" }));
  await assertFails(putReview(db, id, key, { gameNo: 43 }));
});

test("hold and publishing block reject writes", async () => {
  const db = env.unauthenticatedContext().firestore();
  const heldID = randomUUID();
  const existingID = randomUUID();
  const key = newKey();
  await assertSucceeds(putReview(db, existingID, key));
  await env.withSecurityRulesDisabled(async (admin) => {
    await setDoc(doc(admin.firestore(), "boothReviewHolds", heldID), { authorUID: deviceID });
    await setDoc(doc(admin.firestore(), "boothReviewHolds", existingID), { authorUID: deviceID });
  });
  await assertFails(putReview(db, heldID, key));
  await assertFails(putReview(db, existingID, key));
  await env.withSecurityRulesDisabled(async (admin) => {
    await setDoc(doc(admin.firestore(), "boothReviewAccounts", deviceID), { publishingBlocked: true });
  });
  await assertFails(putReview(db, randomUUID(), key));
  await assertSucceeds(removeReview(db, existingID, key));
});

test("only the original anonymous account can claim a legacy document", async () => {
  const authorUID = "legacy-user";
  const id = `${authorUID}_42`;
  const key = newKey();
  const updatedAt = Timestamp.fromMillis(1_000);
  const legacy = reviewData(key, { authorUID, updatedAt });
  delete legacy.editKeyHash;
  await env.withSecurityRulesDisabled(async (admin) => setDoc(reviewRef(admin.firestore(), id), legacy));

  const anonymousToken = { firebase: { sign_in_provider: "anonymous" } };
  const owner = env.authenticatedContext(authorUID, anonymousToken).firestore();
  const other = env.authenticatedContext("different-user", anonymousToken).firestore();
  const signedOut = env.unauthenticatedContext().firestore();

  function claim(db, fields = {}) {
    const batch = writeBatch(db);
    batch.set(keyRef(db, id), { key, submittedAt: serverTimestamp() });
    batch.update(reviewRef(db, id), { editKeyHash: hash(key), ...fields });
    return batch.commit();
  }

  await assertFails(claim(other));
  await assertFails(claim(signedOut));
  await assertFails(claim(owner, { text: "이전 중 본문을 바꿉니다." }));
  await assertSucceeds(claim(owner));
  assert.deepEqual((await getDoc(reviewRef(signedOut, id))).data(), { ...legacy, editKeyHash: hash(key) });
  await assertSucceeds(putReview(signedOut, id, key, { authorUID, score: 100 }));
  await assertSucceeds(removeReview(signedOut, id, key));
});
