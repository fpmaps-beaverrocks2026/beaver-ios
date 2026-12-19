const koreanTerms = [
  "씨발", "씨팔", "시팔", "씨바", "씨벌", "개새끼", "병신", "븅신", "지랄", "꺼져",
  "느금마", "니애미", "애미뒤", "좆", "존나", "죽어버려", "죽여버려",
  "ㅅㅂ", "ㅆㅂ", "ㅆ발", "ㅂㅅ", "ㅈㄹ", "ㅈㄴ", "개같은", "개같네", "엿먹어",
  "섹스", "쎅스", "섹쓰", "딸딸이",
];
const compact = (text) => text.normalize("NFKC").toLowerCase().replace(/[^\p{Letter}\p{Number}]/gu, "");
const blockedTerms = koreanTerms.map(compact);
const englishTerms = [
  "fuck", "fucking", "motherfucker", "bitch", "asshole", "shit", "kill yourself",
  "sex", "porn", "porno", "pussy", "blowjob", "dildo", "rape", "nudes",
];
const englishAlternatives = englishTerms.map((term) => [...compact(term)].join(String.raw`[^\p{L}\p{N}]*`)).join("|");
const englishPattern = new RegExp(`(?<![a-z0-9])(?:${englishAlternatives})(?![a-z0-9])`, "iu");

export function hasObjectionableContent(text, authorName) {
  return [text, authorName].some((value) => {
    if (typeof value !== "string") return true;
    const normalized = value.normalize("NFKC").replace(/\p{Default_Ignorable_Code_Point}/gu, "");
    const containsProfanity = normalized.split("***").some((segment) => {
      const candidate = compact(segment);
      return blockedTerms.some((term) => candidate.includes(term))
        || /시[^\p{L}\p{N}]+발|시발(?!점|역|열차|지점)/u.test(segment)
        || englishPattern.test(segment);
    });
    return containsProfanity
      || /(?:\+82[ .-]?)?0?1[016789][ .-]?\d{3,4}[ .-]?\d{4}/u.test(normalized)
      || /[\w.+-]+@[\w.-]+\.[a-z]{2,}/iu.test(normalized);
  });
}
