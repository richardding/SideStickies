import AppKit
import CoreGraphics
import Foundation

enum SpaceTracker {
    private typealias CGSMainConnectionIDFn = @convention(c) () -> UInt32
    private typealias CGSGetActiveSpaceFn = @convention(c) (UInt32) -> UInt64
    private typealias CGSCopyManagedDisplaySpacesFn = @convention(c) (UInt32) -> CFArray

    private static let skyLightHandle: UnsafeMutableRawPointer? = {
        dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY)
            ?? dlopen(nil, RTLD_LAZY)
    }()

    private static let mainConnectionFn: CGSMainConnectionIDFn? = {
        guard let sym = dlsym(skyLightHandle, "CGSMainConnectionID") else { return nil }
        return unsafeBitCast(sym, to: CGSMainConnectionIDFn.self)
    }()

    private static let activeSpaceFn: CGSGetActiveSpaceFn? = {
        guard let sym = dlsym(skyLightHandle, "CGSGetActiveSpace") else { return nil }
        return unsafeBitCast(sym, to: CGSGetActiveSpaceFn.self)
    }()

    private static let managedDisplaySpacesFn: CGSCopyManagedDisplaySpacesFn? = {
        guard let sym = dlsym(skyLightHandle, "CGSCopyManagedDisplaySpaces") else { return nil }
        return unsafeBitCast(sym, to: CGSCopyManagedDisplaySpacesFn.self)
    }()

    static func currentActiveSpaceID() -> UInt64 {
        guard let mainConnectionFn, let activeSpaceFn else { return 0 }
        let conn = mainConnectionFn()
        return activeSpaceFn(conn)
    }

    static func orderedSpaceIDs() -> [UInt64] {
        guard let mainConnectionFn, let managedDisplaySpacesFn else { return [] }
        let conn = mainConnectionFn()
        let raw = managedDisplaySpacesFn(conn) as NSArray
        var result: [UInt64] = []
        for entry in raw {
            guard let dict = entry as? [String: Any],
                  let spaces = dict["Spaces"] as? [[String: Any]] else { continue }
            for sp in spaces {
                if let id64 = sp["id64"] as? UInt64 {
                    result.append(id64)
                } else if let num = sp["ManagedSpaceID"] as? NSNumber {
                    result.append(num.uint64Value)
                }
            }
        }
        return result
    }

    static func allExistingSpaceIDs() -> Set<UInt64> {
        Set(orderedSpaceIDs())
    }

    static func displayIndex(for spaceID: UInt64) -> Int? {
        guard let idx = orderedSpaceIDs().firstIndex(of: spaceID) else { return nil }
        return idx + 1
    }
}
