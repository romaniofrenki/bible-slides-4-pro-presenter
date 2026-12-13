import OnlineSources
import Testing

private let service = OnlineService(
    id: "stub", name: "Stub", host: "api.example.org", needsKey: true, languages: ["en"], numberings: [:]
)

@Suite struct KeyStoreTests {
    @Test func theEnvironmentGivesTheKeyByTheServicesID() {
        #expect(EnvironmentKeyStore(environment: ["STUB_API_KEY": "k1"]).key(for: service) == "k1")
    }

    @Test func theEnvironmentFallsBackToTheShorterName() {
        #expect(EnvironmentKeyStore(environment: ["STUB_API": "k2"]).key(for: service) == "k2")
        #expect(EnvironmentKeyStore(environment: ["STUB_API_KEY": "k1", "STUB_API": "k2"]).key(for: service) == "k1")
    }

    @Test func theStoreNamesTheVariablesItReads() {
        #expect(EnvironmentKeyStore.variables(for: service) == ["STUB_API_KEY", "STUB_API"])
    }

    @Test func anEmptyOrMissingVariableIsNoKey() {
        #expect(EnvironmentKeyStore(environment: [:]).key(for: service) == nil)
        #expect(EnvironmentKeyStore(environment: ["STUB_API_KEY": ""]).key(for: service) == nil)
        #expect(EnvironmentKeyStore(environment: ["STUB_API_KEY": "", "STUB_API": "k2"]).key(for: service) == "k2")
        #expect(EnvironmentKeyStore(environment: ["OTHER_API_KEY": "k"]).key(for: service) == nil)
    }

    @Test func theMemoryStoreAnswersWhatItWasLastGiven() {
        let keys = MemoryKeyStore(["stub": "k1"])
        #expect(keys.key(for: service) == "k1")
        keys.setKey("k2", for: service)
        #expect(keys.key(for: service) == "k2")
        keys.setKey(nil, for: service)
        #expect(keys.key(for: service) == nil)
        #expect(MemoryKeyStore().key(for: service) == nil)
    }
}
