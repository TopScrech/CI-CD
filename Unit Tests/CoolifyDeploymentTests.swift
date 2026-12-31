import Foundation
import Testing

struct CoolifyDeploymentTests {
    @Test(arguments: [
        ("queued", DeploymentStatus.queued, true),
        ("in_progress", .running, true),
        ("finished", .finished, false),
        ("failed", .failed, false),
        ("cancelled-by-user", .canceled, false),
        ("skipped", .skipped, false),
        ("added-in-a-later-version", .unknown, false)
    ])
    func decodedServerStatus(value: String, status: DeploymentStatus, isActive: Bool) throws {
        let deployment = try decode(status: value)
        #expect(deployment.status == status)
        #expect(deployment.status.isActive == isActive)
    }

    @Test func decodedDeploymentUUID() throws {
        #expect(try decode(status: "queued").uuid == "deployment-id")
    }

    @Test func parsedMicrosecondDates() throws {
        #expect(try decode(status: "finished").durationText != nil)
    }

    @Test func keptUUIDInCache() throws {
        let encoded = try JSONEncoder().encode(decode(status: "in_progress"))
        let restored = try JSONDecoder().decode(CoolifyDeployment.self, from: encoded)
        #expect(restored.uuid == "deployment-id")
        #expect(restored.status == .running)
    }

    @Test func builtActionRequests() throws {
        let domain = "https://coolify.example.com"
        #expect(CoolifyAPIEndpoint.restart("app", domain: domain)?.absoluteString == "\(domain)/api/v1/applications/app/restart")
        #expect(CoolifyAPIEndpoint.cancelDeployment("id", domain: domain)?.absoluteString == "\(domain)/api/v1/deployments/id/cancel")

        let request = try CoolifyAPIRequest.action(CoolifyAPIEndpoint.stop("app", domain: domain), apiKey: " key\n")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer key")
    }

    @Test(arguments: [
        (#"{"message":"Restart request queued.","deployment_uuid":"id"}"#, nil),
        (#"{"message":"Deployment already queued for this commit."}"#, "Deployment already queued for this commit."),
        (
            #"{"message":"Deployment already queued for this commit.","deployment_uuid":"id"}"#,
            "Deployment already queued for this commit."
        )
    ])
    func detectedSkippedDeployment(body: String, message: String?) throws {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let response = try decoder.decode(CoolifyActionResponse.self, from: Data(body.utf8))
        #expect(response.skippedMessage == message)
    }

    private func decode(status: String) throws -> CoolifyDeployment {
        let data = Data("""
        {"deployments":[{"id":1,"deployment_uuid":"deployment-id","status":"\(status)",
        "created_at":"2026-10-26T12:00:00.000000Z","updated_at":"2026-10-26T12:01:05.123456Z",
        "commit_message":null,"logs":null}]}
        """.utf8)
        let url = try #require(URL(string: "https://coolify.example.com"))
        let response = try #require(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil))
        let decoded = try CoolifyAPIResponse.decode(DeploymentResponse.self, from: data, response: response)
        return try #require(decoded.deployments.first)
    }
}
