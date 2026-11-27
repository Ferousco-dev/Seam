import Darwin

/// Socket deadlines shared by the TCP transports.
///
/// The agent answers every 500 ms heartbeat `PING` with a `PONG`, so a healthy link is never
/// silent for long. Without deadlines a dead Wi-Fi link (phone left the network, Mac slept) kept
/// reads blocked until the kernel's TCP retransmission timeout — minutes — while the transport
/// still reported `.ready`, and a full send buffer blocked writers (including the main-thread
/// event tap) indefinitely.
enum SocketTimeouts {
    /// No inbound byte for this long means the peer is gone. Matches the agent's
    /// `HEARTBEAT_TIMEOUT_MS`; also bounds the mutual-auth handshake.
    static let readMilliseconds = 3000
    /// Upper bound for one blocking write. Keeps a stalled link from freezing the caller.
    static let writeMilliseconds = 500

    static func apply(to fd: Int32) {
        var rcv = timeval(readMilliseconds)
        Darwin.setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &rcv, socklen_t(MemoryLayout<timeval>.size))
        var snd = timeval(writeMilliseconds)
        Darwin.setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &snd, socklen_t(MemoryLayout<timeval>.size))
    }

    /// Short receive deadline so a blocked `recv` on a UDP socket wakes up to notice shutdown.
    static func applyUdpReceivePoll(to fd: Int32) {
        var rcv = timeval(500)
        Darwin.setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &rcv, socklen_t(MemoryLayout<timeval>.size))
    }

    /// True for the errno a timed-out blocking read or write reports.
    static func isTimeout(_ err: Int32) -> Bool {
        err == EAGAIN || err == EWOULDBLOCK
    }
}

private extension timeval {
    init(_ milliseconds: Int) {
        self.init(tv_sec: milliseconds / 1000, tv_usec: Int32((milliseconds % 1000) * 1000))
    }
}
