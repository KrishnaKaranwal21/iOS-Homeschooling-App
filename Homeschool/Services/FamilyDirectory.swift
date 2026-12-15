import Foundation
import CryptoKit

enum FamilyDirectory {
    static let parents: [Parent] = []
}

// Recognize only shipped fixtures. Retain user-created events and additional messages.
enum LegacyFixtures {
    private static let events: Set<String> = [
        "2480524cf50b35b6d2ee7727072aee3818d0df78151948cc41f00b437bea8c58",
        "0aee8c9d99f070e48525b2fe4cb01838674bfd680f7e019db3df1abad04e31ee",
        "17b50a1f05e78fd16b8caf797eab474569e5eaceb95fd631f09645925049efd1",
        "4fa8e4072590e2f0d6e2a816fad42a245faa276094a0ce66a3cee6dc3bb7baf8",
        "82c0c9b1c73b228328b1ea3eb1e13d725edf7be40b5d7b5390e71c09f41d46a7",
        "b552ca7456f43750ac5fb4febec7b4c53c0786a1307933bc1bd92db11a703ed5",
        "1290abe4a0bb1daef3ce5649eea8b8539e48867f83b6a4aa32bf09bc7489b208",
        "efe2662e3a7756cb56d9fb47022c02be3f01b999dfaf18920762c79fa70c213f",
        "f65e7bd79478d3eb34b52979ae739a5cdd45049cca08324734f50c7abde97503",
        "dd7237b805388ddd3ce9180d9c7777fcc5f2ee58e6c4ada1dd9d702504468421",
        "cfac56a805629a458519914b48578a8c1b1363b5c42484a0a87ad1fa190273b3",
        "141f9c080e124cc059df3b61407f5250fb420aa38d632893de73f1d702812c4a",
        "c366c6c872b7bd62dd963620f59a35def748b965fe2f93d514c857d088c18cbf",
        "3dc34218ea55e2ffdc0f3b242abe631b584bcac983163d73517a9a5212e13c3e",
        "d73cd21a1f3b5e08c5ef44d3934457b2986ec2faca4235d9ab9b8b4b7041087c",
        "ecfe438b46ee98cf787f9ef596001a5178b9bf042834b440d9b22ddeb79bb15b",
        "57bfce168f99d70f13a9063d8cd670b1e1c3cc44ef9c41b48cf9f06fa23308b4",
        "a8152cdf7a0bf84f1b038ad2e6fb0eee534d5cd05eef57d859495c6176609107",
        "a9d583e8a65a96fdfe52a9d6747d6a5a5c49278c251b6727cfb3c3fd8d44e50f",
        "8e5d0286b3b6146b3f60c12074359fd7ef0ba7a07a30838972c6731b43f0044e"
    ]
    private static let messages: Set<String> = [
        "b46f5ef6311003615d7f1e53d78fd01ea6a8f217e613d87ec81c982a61d9ca1e",
        "df24929c39fe6afcc24095abda8396f1c584a1d94d5f18df8c0d71960f914355",
        "8dac023aec339673f2bea5d8203c78802c0d58aa6f44fd744df00243d7254185",
        "7f472df9aabe4bfaf9ab5e468896f8776b6c41c2e223583d3e161039dadd2cba",
        "8b631a2f85caaaab3d04dbf14f8596eeb79bbbabc1d80844e684eedb142e9e68",
        "6cd9964b2cd4701e68c892eb2a9fa9f9ba0610eda829ae1527c1a883402a1dfb",
        "f3d90c04e6f20148de28beb7a42afa0fb9c720809a88b737cbc207fcdaebfe92",
        "e69c98ca9e05db920162ef7eb16d294cc7cd8cf89f39a661ac04893631de8071",
        "637c8842a3e8f22d3895f3cc2d78711c6d687c248b2faa9c59e392d2bc15f097",
        "15d39045e5096cb9e2132337406d679533feb9a48afefbc0988196e6e9fd715c",
        "1e5201ef3d2e953e2fb50a820c19eb9a99618e736ce1b6d46dd320b9a2ccbde9",
        "1479f4059cff26db64f3fcb7d1c249deb953af4ad57cb21f4544cf6a9579518d",
        "9bf57e061f58bf2f1b5850b12ee9afa5c0fa73500724e2c308066307743b252b",
        "d3aaa58d8a7c011447e3ab42e6acd9b201c0b954ff05ea1602c767515bcf9d2f",
        "2ecf7ec2e0c73f657b5f1d9e91eeab04ae82ef372d9678f63a7615ee12ebc488",
        "2c97d2522ef09700f401a9b7858daa4a51e1d37d6a559c68430ca1fc5313073c",
        "056aef0a1c8b43817c0f62f132a31527ddc0f99c1103d25b13d149058eeb9041",
        "425aee6ec31486876bc0006d490b9e4e0a56c0e93efc68c2821ae5fc9978cf3b",
        "6d9ba28dbdb54b88ff2e5b5c85017d14a328d6e4ca583338e3bc4d9d5d3e2f19",
        "970f768879eadd1c721606020fab197d4bc1248a0f21b45beaf04127a1960870",
        "a0181f6b9bb60f0a591e81150bae752c52a116113041566488a6e382ee3e118f",
        "86606271cae44408617a75b28d470c73f127b51628e48ce6547793987047248d"
    ]
    static func key(_ title: String, _ content: String) -> String {
        SHA256.hash(data: Data((title + "|" + content).utf8)).map { String(format: "%02x", $0) }.joined()
    }
    static func isFixture(_ event: Event) -> Bool {
        events.contains(key(event.title, event.host)) && (!event.isHostedByMe ||
            event.about.hasPrefix("An early-morning walk to spot and sketch local birds."))
    }
    static func cleaned(_ threads: [ChatThread]) -> [ChatThread] {
        threads.compactMap { original in
            var thread = original
            thread.messages.removeAll { messages.contains(key(original.title, $0.text)) }
            guard thread.messages.count != original.messages.count else { return original }
            thread.unreadCount = 0
            return thread.messages.isEmpty ? nil : thread
        }
    }
}
