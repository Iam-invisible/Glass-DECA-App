//
//  AppMetadata.swift
//  LCVI DECA Study App
//

import Foundation

enum AppMetadata {
    static var shortVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
    }

    static var versionDisplay: String {
        build.isEmpty ? shortVersion : "\(shortVersion) (\(build))"
    }
}
