import Testing
@testable import BEAVERROCKS

@Suite("평론 소유권")
struct ReviewOwnershipTests {
    private let documentID = "my-review"
    private let hashOfABC = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"

    @Test func 로컬_영수증만_있어도_내_평론이다() {
        #expect(ReviewOwnership.isMine(
            documentID: documentID, editKeyHash: nil, localReceiptIDs: [documentID], keychainKeys: [:]
        ))
    }

    @Test func 저장된_키의_해시가_일치하면_내_평론이다() {
        #expect(ReviewOwnership.isMine(
            documentID: documentID, editKeyHash: hashOfABC, localReceiptIDs: [], keychainKeys: [documentID: "abc"]
        ))
    }

    @Test func 저장된_키의_해시가_다르면_다른_평론이다() {
        #expect(!ReviewOwnership.isMine(
            documentID: documentID, editKeyHash: hashOfABC, localReceiptIDs: [], keychainKeys: [documentID: "wrong"]
        ))
    }

    @Test func 해당_문서의_키가_없으면_다른_평론이다() {
        #expect(!ReviewOwnership.isMine(
            documentID: documentID, editKeyHash: hashOfABC, localReceiptIDs: ["other"], keychainKeys: ["other": "abc"]
        ))
    }

    @Test func 서버_해시가_없으면_저장된_키만으로는_소유권을_확인할_수_없다() {
        #expect(!ReviewOwnership.isMine(
            documentID: documentID, editKeyHash: nil, localReceiptIDs: [], keychainKeys: [documentID: "abc"]
        ))
    }
}
