import assert from "node:assert/strict";
import test from "node:test";
import { hasObjectionableContent } from "./content.js";

test("filters the review body and nickname before posting", () => {
  assert.equal(hasObjectionableContent("좋았어요.", "씨 발"), true);
  assert.equal(hasObjectionableContent("시발", ""), true);
  assert.equal(hasObjectionableContent("시발 점수는 좋았어요.", ""), true);
  assert.equal(hasObjectionableContent("아니 시.발.", ""), true);
  assert.equal(hasObjectionableContent("좋았어요.", "ㅆ ㅂ"), true);
  assert.equal(hasObjectionableContent("ＦＵＣＫ", "비버"), true);
  assert.equal(hasObjectionableContent("f . u . c . k", "비버"), true);
  assert.equal(hasObjectionableContent("병\u200b신", ""), true);
  assert.equal(hasObjectionableContent("연락처 010-1234-5678", ""), true);
  assert.equal(hasObjectionableContent("재밌어요", "hello@example.com"), true);
});

test("allows ordinary criticism, game names and optional nicknames", () => {
  assert.equal(hasObjectionableContent("재밌지만 조작이 조금 불편했어요.", ""), false);
  assert.equal(hasObjectionableContent("경계의 전당포 B001 추천", "고산"), false);
  assert.equal(hasObjectionableContent("Shitake 퍼즐이 재미있었어요.", ""), false);
  assert.equal(hasObjectionableContent("게임의 시발점인 역을 재현했어요.", ""), false);
  assert.equal(hasObjectionableContent("씨 [***] 발", ""), false);
});

test("flags sexual terms and their normalized forms in the review body and nickname", () => {
  const terms = [
    "섹스", "섹 스", "섹.스", "쎅스", "섹쓰", "딸딸이",
    "sex", "ＳＥＸ", "S E X", "p.o.r.n", "porn", "porno", "pussy", "blowjob", "dildo", "rape", "nudes",
  ];
  for (const term of terms) {
    assert.equal(hasObjectionableContent(term, ""), true, term);
    assert.equal(hasObjectionableContent("좋았어요.", term), true, term);
  }
});

test("allows ordinary words and phrases that resemble sexual terms", () => {
  const phrases = [
    "보지 마세요", "자지 마", "자위대", "섹시한 디자인", "야스오", "땅따먹기", "ㅅㅅ", "씹는 맛",
    "sexy", "Sussex", "sextant", "grape", "scrape", "cockpit",
    "눌러야 동작해요", "싱가포르 노선", "한강 간 느낌이에요",
  ];
  for (const phrase of phrases) {
    assert.equal(hasObjectionableContent(phrase, ""), false, phrase);
    assert.equal(hasObjectionableContent("좋았어요.", phrase), false, phrase);
  }
});
