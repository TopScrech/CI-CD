import Foundation

enum CoolifyAPIResponse {
    static func decode<Value: Decodable>(_ type: Value.Type, from data: Data, response: URLResponse) throws -> Value {
        try validate(data, response: response)
        return try decoder.decode(type, from: data)
    }

    static func validate(_ data: Data, response: URLResponse) throws {
        guard let response = response as? HTTPURLResponse else {
            throw CoolifyAPIError.invalidResponse
        }

        guard (200..<300).contains(response.statusCode) else {
            let error = try? decoder.decode(CoolifyAPIErrorResponse.self, from: data)
            throw CoolifyAPIError.requestFailed(statusCode: response.statusCode, message: error?.message)
        }
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }
}
