import Foundation

/// How much of your Claude plan is used. Claude says so with each answer.
public struct PlanUse: Codable, Equatable, Sendable {
    public struct Window: Codable, Equatable, Sendable {
        public var used: Double, resets: Date
        public init(used: Double, resets: Date) { (self.used, self.resets) = (used, resets) }
    }
    public var fiveHours: Window?, week: Window?
    public var asOf: Date
    public init(fiveHours: Window?, week: Window?, asOf: Date) { (self.fiveHours, self.week, self.asOf) = (fiveHours, week, asOf) }
}
