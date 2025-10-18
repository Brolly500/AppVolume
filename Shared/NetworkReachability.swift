//
//  NetworkReachability.swift
//  Shared
//
//  Simple network reachability monitoring
//

import Foundation
import Network

public class NetworkReachability {
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "NetworkReachability")
    private var isMonitoring = false
    private var _isReachable = true
    
    public var isReachable: Bool {
        return _isReachable
    }
    
    private var reachabilityChangedCallback: ((Bool) -> Void)?
    
    public init() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                self?._isReachable = path.status == .satisfied
                self?.reachabilityChangedCallback?(self?._isReachable ?? false)
            }
        }
    }
    
    deinit {
        stopMonitoring()
    }
    
    public func startMonitoring(callback: @escaping (Bool) -> Void) {
        guard !isMonitoring else { return }
        
        reachabilityChangedCallback = callback
        monitor.start(queue: queue)
        isMonitoring = true
    }
    
    public func stopMonitoring() {
        guard isMonitoring else { return }
        
        monitor.cancel()
        isMonitoring = false
        reachabilityChangedCallback = nil
    }
}

// MARK: - Simple Network Check

public extension NetworkReachability {
    
    /// Быстрая проверка доступности интернета
    static func quickCheck(completion: @escaping (Bool) -> Void) {
        guard let url = URL(string: "https://www.google.com") else {
            completion(false)
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 5.0
        
        URLSession.shared.dataTask(with: request) { _, response, error in
            let isReachable = (response as? HTTPURLResponse)?.statusCode == 200
            DispatchQueue.main.async {
                completion(isReachable)
            }
        }.resume()
    }
}
