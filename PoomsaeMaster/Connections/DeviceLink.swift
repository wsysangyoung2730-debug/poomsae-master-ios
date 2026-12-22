import Combine
import Foundation
import Network
import Security

@MainActor
final class DeviceLink: ObservableObject {
    enum Phase: Equatable {
        case idle, hosting(String), browsing, negotiating, invited(String), connected(String)
    }

    private static let service = "_pm-score._tcp"
    private static let alphabet = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
    private static let networkHint = "두 기기의 Wi-Fi와 설정 › 개인정보 보호 및 보안 › 로컬 네트워크 권한을 확인해 주세요."

    @Published private(set) var phase = Phase.idle
    @Published private(set) var nearby: [String] = []
    @Published private(set) var selection: UUID?
    @Published private(set) var incoming: ScoreTransfer?
    @Published private(set) var sending: UUID?
    @Published private(set) var notice: String?

    var receive: ((ScoreRecord) throws -> Void)?
    let localName = "PM-\(Int.random(in: 1000...9999))"
    private let loopbackOnly: Bool
    private(set) var loopbackPort: NWEndpoint.Port?
    private var listener: NWListener?
    private var browser: NWBrowser?
    private var addresses: [String: NWEndpoint] = [:]
    private var connection: NWConnection?
    private var discoveryTimeout: Task<Void, Never>?
    private var handshakeTimeout: Task<Void, Never>?
    private var receiptTimeout: Task<Void, Never>?
    private var decisionTimeout: Task<Void, Never>?

    init(loopbackOnly: Bool = false) {
        self.loopbackOnly = loopbackOnly
    }

    var isConnected: Bool {
        if case .connected = phase { return true }
        return false
    }

    var statusText: String {
        if incoming != nil { return "기록 수신 요청" }
        return switch phase {
        case .idle: "연결 안 됨"
        case .hosting: "연결 대기 중"
        case .browsing: "기기 찾는 중"
        case .negotiating: "연결 확인 중"
        case .invited: "연결 요청"
        case .connected(let name): "\(name) 연결됨"
        }
    }

    func prepareToSend(_ record: ScoreRecord) {
        guard sending == nil else {
            notice = "먼저 보낸 기록의 저장 응답을 기다리고 있어요."
            return
        }
        selection = record.id
        notice = nil
    }

    func clearSelection() {
        guard sending == nil else { return }
        selection = nil
    }

    // Bonjour에는 임시 기기 번호만 공개하고 코드는 양쪽 기기에서 TLS 키로만 사용한다.
    private func parameters(_ code: String) -> NWParameters {
        let tls = NWProtocolTLS.Options()
        let key = Data(code.utf8).withUnsafeBytes { DispatchData(bytes: $0) }
        let identity = Data("pm-score-v1".utf8).withUnsafeBytes { DispatchData(bytes: $0) }
        sec_protocol_options_add_pre_shared_key(tls.securityProtocolOptions, key as __DispatchData, identity as __DispatchData)
        if let suite = tls_ciphersuite_t(rawValue: TLS_PSK_WITH_AES_128_GCM_SHA256) {
            sec_protocol_options_append_tls_ciphersuite(tls.securityProtocolOptions, suite)
        }
        let parameters = NWParameters(tls: tls)
        if loopbackOnly {
            parameters.requiredInterfaceType = .loopback
        } else {
            parameters.includePeerToPeer = true
        }
        return parameters
    }

    func host() {
        guard phase == .idle else { return }
        notice = nil
        let code = String((0..<16).compactMap { _ in Self.alphabet.randomElement() })
        do {
            let server = try NWListener(using: parameters(code))
            listener = server
            if !loopbackOnly {
                server.service = .init(name: localName, type: Self.service)
            }
            server.newConnectionHandler = { [weak self, weak server] next in
                Task { @MainActor in
                    guard let self, let server, self.listener === server, self.connection == nil else {
                        next.cancel()
                        return
                    }
                    self.begin(next, destination: nil)
                }
            }
            server.stateUpdateHandler = { [weak self, weak server] state in
                Task { @MainActor in
                    guard let self, let server, self.listener === server else { return }
                    switch state {
                    case .failed: self.stop(Self.networkHint)
                    case .waiting: self.notice = Self.networkHint
                    case .ready:
                        if self.loopbackOnly { self.loopbackPort = server.port }
                        self.notice = nil
                    default: break
                    }
                }
            }
            phase = .hosting(code)
            expireDiscovery()
            server.start(queue: .main)
        } catch {
            stop(Self.networkHint)
        }
    }

    func browse(localPeer: DeviceLink? = nil) {
        guard phase == .idle else { return }
        notice = nil
        // 루프백에서는 Bonjour 탐색만 생략한다. 연결 코드, TLS, 수락과 접수 처리는 동일하다.
        if loopbackOnly {
            guard let localPeer, let port = localPeer.loopbackPort else { return }
            addresses[localPeer.localName] = .hostPort(host: .ipv4(.loopback), port: port)
            nearby = [localPeer.localName]
            phase = .browsing
            expireDiscovery()
            return
        }
        let parameters = NWParameters()
        parameters.includePeerToPeer = true
        let search = NWBrowser(for: .bonjour(type: Self.service, domain: nil), using: parameters)
        browser = search
        search.browseResultsChangedHandler = { [weak self, weak search] results, _ in
            Task { @MainActor in
                guard let self, let search, self.browser === search else { return }
                self.addresses.removeAll()
                for result in results {
                    if case .service(let name, _, _, _) = result.endpoint, LinkPacket.isDeviceName(name) {
                        self.addresses[name] = result.endpoint
                    }
                }
                self.nearby = self.addresses.keys.sorted()
            }
        }
        search.stateUpdateHandler = { [weak self, weak search] state in
            Task { @MainActor in
                guard let self, let search, self.browser === search else { return }
                switch state {
                case .failed: self.stop(Self.networkHint)
                case .waiting: self.notice = Self.networkHint
                case .ready: self.notice = nil
                default: break
                }
            }
        }
        phase = .browsing
        expireDiscovery()
        search.start(queue: .main)
    }

    static func normalize(_ input: String) -> String {
        String(input.uppercased().filter { alphabet.contains($0) }.prefix(16))
    }

    func join(_ name: String, code: String) {
        guard phase == .browsing, let endpoint = addresses[name], code.count == 16, code == Self.normalize(code) else { return }
        begin(NWConnection(to: endpoint, using: parameters(code)), destination: name)
    }

    private func begin(_ channel: NWConnection, destination: String?) {
        stopDiscovery()
        phase = .negotiating
        notice = nil
        connection = channel
        handshakeTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(45))
            guard !Task.isCancelled else { return }
            self?.stop("연결 요청이 만료됐어요. 두 기기에서 다시 시도해 주세요.")
        }
        channel.stateUpdateHandler = { [weak self, weak channel] state in
            Task { @MainActor in
                guard let self, let channel, self.connection === channel else { return }
                switch state {
                case .ready:
                    // 연결 코드로 인증된 세션에서만 기기 번호와 기록을 교환한다.
                    guard let tls = channel.metadata(definition: NWProtocolTLS.definition) as? NWProtocolTLS.Metadata,
                          sec_protocol_metadata_get_negotiated_tls_ciphersuite(
                              tls.securityProtocolMetadata
                          ).rawValue == TLS_PSK_WITH_AES_128_GCM_SHA256 else {
                        self.stop("연결 코드를 확인할 수 없어요. 두 기기에서 다시 시도해 주세요.")
                        return
                    }
                    if destination != nil { self.write(.hello(self.localName)) }
                    self.read(channel, destination: destination)
                case .failed, .cancelled: self.connectionLost()
                default: break
                }
            }
        }
        channel.start(queue: .main)
    }

    private func read(_ channel: NWConnection, destination: String?, length: Int? = nil) {
        let expected = length ?? 4
        channel.receive(minimumIncompleteLength: expected, maximumLength: expected) {
            [weak self, weak channel] bytes, _, finished, error in
            Task { @MainActor in
                guard let self, let channel, self.connection === channel else { return }
                guard error == nil, let bytes, bytes.count == expected else {
                    self.connectionLost()
                    return
                }
                if length == nil, let size = LinkPacket.length(from: bytes) {
                    self.read(channel, destination: destination, length: size)
                } else if length != nil, let packet = LinkPacket.decode(bytes) {
                    self.handle(packet, destination: destination)
                    if self.connection === channel {
                        if finished { self.connectionLost() }
                        else { self.read(channel, destination: destination) }
                    }
                } else {
                    self.stop("올바른 채점 데이터가 아니어서 연결을 해제했어요.")
                }
            }
        }
    }

    private func write(_ packet: LinkPacket) {
        guard let connection, let data = packet.framed() else {
            stop("데이터를 보낼 수 없어요. 기록과 연결을 확인해 주세요.")
            return
        }
        connection.send(content: data, completion: .contentProcessed { [weak self, weak connection] error in
            guard error != nil else { return }
            Task { @MainActor in
                guard let self, let connection, self.connection === connection else { return }
                self.connectionLost()
            }
        })
    }

    private func handle(_ packet: LinkPacket, destination: String?) {
        switch (phase, packet) {
        case (.negotiating, .hello(let name)) where destination == nil:
            phase = .invited(name)
        case (.negotiating, .accepted) where destination != nil:
            if let destination { connected(to: destination) }
        case (.connected, .record(let transfer)):
            guard incoming == nil else {
                write(.receipt(transfer.id, .declined))
                return
            }
            incoming = transfer
            decisionTimeout = Task { [weak self] in
                try? await Task.sleep(for: .seconds(60))
                guard !Task.isCancelled else { return }
                self?.respond(save: false)
                self?.notice = "수신 요청이 만료됐어요."
            }
        case (.connected, .receipt(let id, let status)):
            guard id == sending else { return }
            sending = nil
            receiptTimeout?.cancel()
            switch status {
            case .saved:
                selection = nil
                notice = "상대 기기의 보관함에 저장됐어요."
            case .declined: notice = "상대 기기가 기록을 받지 않았어요."
            case .failed: notice = "상대 기기에서 저장하지 못했어요. 다시 보내 주세요."
            }
        default:
            stop("연결 순서가 맞지 않아요. 다시 연결해 주세요.")
        }
    }

    private func connected(to name: String) {
        handshakeTimeout?.cancel()
        phase = .connected(name)
    }

    func accept() {
        guard case .invited(let name) = phase else { return }
        connected(to: name)
        write(.accepted)
    }

    func send(_ record: ScoreRecord) {
        guard isConnected, sending == nil, selection == record.id, record.isValid else { return }
        let transfer = ScoreTransfer(record: record)
        sending = transfer.id
        notice = nil
        write(.record(transfer))
        receiptTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(70))
            guard !Task.isCancelled, self?.sending == transfer.id else { return }
            self?.sending = nil
            self?.notice = "저장 응답이 없어요. 상대 기기의 보관함을 확인하고 다시 보내 주세요."
        }
    }

    func respond(save: Bool) {
        guard let incoming else { return }
        decisionTimeout?.cancel()
        self.incoming = nil
        let result = save ? incoming.store(using: receive) : .declined
        switch result {
        case .saved: notice = "받은 기록을 보관함에 저장했어요."
        case .failed: notice = "기록을 저장하지 못했어요. 보관함을 확인해 주세요."
        case .declined: notice = nil
        }
        write(.receipt(incoming.id, result))
    }

    private func expireDiscovery() {
        discoveryTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(180))
            guard !Task.isCancelled else { return }
            self?.stop("기기 탐색 시간이 지났어요. 다시 시작해 주세요.")
        }
    }

    private func stopDiscovery() {
        discoveryTimeout?.cancel()
        listener?.cancel()
        listener = nil
        loopbackPort = nil
        browser?.cancel()
        browser = nil
        addresses.removeAll()
        nearby.removeAll()
    }

    private func connectionLost() {
        stop(isConnected ? "기기와의 연결이 끊겼어요." : "연결하지 못했어요. 새 코드와 상대 기기의 승인을 확인해 주세요.")
    }

    func disconnect() {
        if phase != .idle { stop(nil) }
    }

    private func stop(_ message: String?) {
        stopDiscovery()
        handshakeTimeout?.cancel()
        receiptTimeout?.cancel()
        decisionTimeout?.cancel()
        connection?.cancel()
        connection = nil
        phase = .idle
        incoming = nil
        notice = sending == nil ? message : "연결이 끊겨 저장 여부를 확인하지 못했어요. 상대 기기의 보관함을 확인해 주세요."
        sending = nil
    }
}
