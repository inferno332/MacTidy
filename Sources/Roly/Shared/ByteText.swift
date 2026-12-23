// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

func bytes(_ value: Int64) -> String {
    value.formatted(.byteCount(style: .file))
}

/// Calm capacity text: drops noisy second decimals at 100 GB+ (`299,99 GB` → `300 GB`).
func capacityBytes(_ value: Int64) -> String {
    guard value >= 100_000_000_000 else { return bytes(value) }
    let parts = shortBytes(Double(value))
    return "\(parts.number) \(parts.unit)"
}

/// Memory is counted in powers of two, so 16 GB of RAM reads as 16 GB.
func memoryBytes(_ count: Int64) -> String { count.formatted(.byteCount(style: .memory)) }

/// For tables: one decimal from a gigabyte up, so columns line up.
func shortMemory(_ count: Int64) -> String {
    let size = Double(count) / 1_048_576
    return size >= 1000 ? (size / 1024).formatted(.number.precision(.fractionLength(1))) + " GB" : "\(Int(size.rounded())) MB"
}

/// A size cut to what fits beside a big number, such as ("189", "GB").
func shortBytes(_ value: Double) -> (number: String, unit: String) {
    var value = max(value, 0), unit = 0
    let units = ["B", "KB", "MB", "GB", "TB"]
    while value >= 999.5, unit < units.count - 1 { value /= 1000; unit += 1 }
    let digits = value < 10 && unit > 1 ? 1 : 0
    return (value.formatted(.number.precision(.fractionLength(0...digits))), units[unit])
}

func shortRate(_ value: Double) -> String {
    let text = shortBytes(value)
    return "\(text.number) \(text.unit)/s"
}
