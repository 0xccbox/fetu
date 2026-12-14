import Foundation
import Security

/// Общий App Group и защищённое хранилище для Runner и PacketTunnel на iOS.
enum FetuAppGroup {
  static let identifier = "group.com.fetu.app"
  static let tunnelBundleIdentifier = "com.fetu.app.PacketTunnel"
  static let keychainService = "com.fetu.app.tunnel"
  static let configAccount = "active_config_v1"
  static let maxSingleRuleSetBytes = 2 * 1024 * 1024
  static let maxTotalRuleSetBytes = 6 * 1024 * 1024
  static let errorFileName = "error_state.json"

  static var containerURL: URL? {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
  }

  static var workingDirectory: URL? {
    guard let base = containerURL?.appendingPathComponent("working", isDirectory: true) else {
      return nil
    }
    try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
    return base
  }

  static var tempDirectory: URL? {
    guard let base = containerURL?.appendingPathComponent("tmp", isDirectory: true) else {
      return nil
    }
    try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
    return base
  }

  static func saveErrorState(code: String?) {
    guard let dir = containerURL else { return }
    let url = dir.appendingPathComponent(errorFileName)
    if let code, !code.isEmpty {
      let data = try? JSONSerialization.data(withJSONObject: ["error": code])
      try? data?.write(to: url, options: [.atomic])
    } else {
      try? FileManager.default.removeItem(at: url)
    }
  }

  static func loadErrorState() -> String? {
    guard let dir = containerURL else { return nil }
    let url = dir.appendingPathComponent(errorFileName)
    guard
      let data = try? Data(contentsOf: url),
      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let code = json["error"] as? String
    else {
      return nil
    }
    return code
  }

  static func saveConfigToKeychain(_ configJson: String) -> Bool {
    guard let data = configJson.data(using: .utf8) else { return false }
    clearKeychainConfig()
    let query: [CFString: Any] = [
      kSecClass: kSecClassGenericPassword,
      kSecAttrService: keychainService,
      kSecAttrAccount: configAccount,
      kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
      kSecValueData: data,
    ]
    return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
  }

  static func loadConfigFromKeychain() -> String? {
    let query: [CFString: Any] = [
      kSecClass: kSecClassGenericPassword,
      kSecAttrService: keychainService,
      kSecAttrAccount: configAccount,
      kSecReturnData: kCFBooleanTrue as Any,
      kSecMatchLimit: kSecMatchLimitOne,
    ]
    var item: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
          let data = item as? Data
    else {
      return nil
    }
    return stripLegacyClashApi(from: data) ?? String(data: data, encoding: .utf8)
  }

  /// Удаляет устаревший `experimental.clash_api` из Keychain-конфигов прошлых версий (iOS libbox без `with_clash_api`).
  private static func stripLegacyClashApi(from data: Data) -> String? {
    guard
      var root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
      var experimental = root["experimental"] as? [String: Any],
      experimental.removeValue(forKey: "clash_api") != nil
    else {
      return nil
    }
    if experimental.isEmpty {
      root.removeValue(forKey: "experimental")
    } else {
      root["experimental"] = experimental
    }
    guard
      let sanitized = try? JSONSerialization.data(withJSONObject: root),
      let text = String(data: sanitized, encoding: .utf8)
    else {
      return nil
    }
    return text
  }

  static func clearKeychainConfig() {
    let query: [CFString: Any] = [
      kSecClass: kSecClassGenericPassword,
      kSecAttrService: keychainService,
      kSecAttrAccount: configAccount,
    ]
    SecItemDelete(query as CFDictionary)
  }

  /// Проверяет размер локальных `.srs` файлов, чтобы не превысить лимит памяти NetworkExtension.
  static func validateRuleSetBudget(configJson: String) -> Bool {
    guard
      let data = configJson.data(using: .utf8),
      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let route = root["route"] as? [String: Any],
      let ruleSets = route["rule_set"] as? [[String: Any]]
    else {
      return true
    }
    var totalBytes = 0
    let fm = FileManager.default
    for item in ruleSets {
      guard let path = item["path"] as? String, !path.isEmpty else { continue }
      guard let attrs = try? fm.attributesOfItem(atPath: path),
            let size = attrs[.size] as? NSNumber
      else {
        continue
      }
      let fileBytes = size.intValue
      if fileBytes > maxSingleRuleSetBytes {
        return false
      }
      totalBytes += fileBytes
      if totalBytes > maxTotalRuleSetBytes {
        return false
      }
    }
    return true
  }
}
