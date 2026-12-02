import Foundation

/// Ein Suchergebnis der Stadtsuche.
struct CityResult: Identifiable, Sendable {
    let id: Int
    let name: String
    /// z. B. "Baden-Württemberg, Deutschland"
    let detail: String
    let coordinate: Coordinate
}

/// Sucht Orte per Name über die kostenlose Geocoding-API von Open-Meteo.
/// (Gesendet wird nur der eingetippte Ortsname.)
enum CitySearch {
    static func search(_ query: String) async throws -> [CityResult] {
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        components.queryItems = [
            URLQueryItem(name: "name", value: query),
            URLQueryItem(name: "count", value: "8"),
            URLQueryItem(name: "language", value: "de"),
        ]
        let (data, _) = try await URLSession.shared.data(from: components.url!)
        let response = try JSONDecoder().decode(Response.self, from: data)

        return (response.results ?? []).map { r in
            CityResult(
                id: r.id,
                name: r.name,
                detail: [r.admin1, r.country].compactMap { $0 }.joined(separator: ", "),
                coordinate: Coordinate(latitude: r.latitude, longitude: r.longitude)
            )
        }
    }

    private struct Response: Decodable {
        let results: [Result]? // fehlt komplett, wenn nichts gefunden wurde
        struct Result: Decodable {
            let id: Int
            let name: String
            let latitude: Double
            let longitude: Double
            let country: String?
            let admin1: String? // Bundesland / Region
        }
    }
}
