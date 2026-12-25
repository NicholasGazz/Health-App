import Foundation

/// Average after dropping the highest and lowest fifth, so odd days cannot distort it.
public func typical(_ values: [Double]) -> Double {
    let sorted = values.sorted(), cut = Int(Double(sorted.count) * 0.2)
    let kept = sorted[cut..<(sorted.count - cut)]
    return kept.reduce(0, +) / Double(kept.count)
}

func median(_ values: [Double]) -> Double {
    let s = values.sorted(), n = s.count
    return n % 2 == 1 ? s[n / 2] : (s[n / 2 - 1] + s[n / 2]) / 2
}

/// Usual distance from a centre, scaled to match a standard deviation.
func scatterSize(_ distances: [Double]) -> Double { 1.4826 * median(distances.map(abs)) }

func correlation(_ a: [Double], _ b: [Double]) -> Double {
    let n = Double(a.count), ma = a.reduce(0, +) / n, mb = b.reduce(0, +) / n
    var ab = 0.0, aa = 0.0, bb = 0.0
    for (x, y) in zip(a, b) { ab += (x - ma) * (y - mb); aa += (x - ma) * (x - ma); bb += (y - mb) * (y - mb) }
    return aa > 0 && bb > 0 ? ab / (aa * bb).squareRoot() : 0
}

/// Position of each value in order, sharing the average position between ties.
func ranks(_ values: [Double]) -> [Double] {
    let order = values.indices.sorted { values[$0] < values[$1] }
    var result = [Double](repeating: 0, count: values.count), i = 0
    while i < order.count {
        var j = i
        while j + 1 < order.count, values[order[j + 1]] == values[order[i]] { j += 1 }
        for k in i...j { result[order[k]] = Double(i + j) / 2 }
        i = j + 1
    }
    return result
}

/// The middle slope of every pair of points, which a few odd points cannot tilt (Theil-Sen).
/// Certainty is the Mann-Kendall score: how consistently later points sit above or below earlier ones.
func steadySlope(_ points: [(x: Double, y: Double)]) -> (slope: Double, certainty: Double)? {
    guard points.count >= 4 else { return nil }
    var slopes: [Double] = [], score = 0.0
    for i in points.indices {
        for j in points.indices where j > i {
            slopes.append((points[j].y - points[i].y) / (points[j].x - points[i].x))
            score += points[j].y > points[i].y ? 1 : points[j].y < points[i].y ? -1 : 0
        }
    }
    let n = Double(points.count)
    return (median(slopes), max(0, abs(score) - 1) / (n * (n - 1) * (2 * n + 5) / 18).squareRoot())
}
