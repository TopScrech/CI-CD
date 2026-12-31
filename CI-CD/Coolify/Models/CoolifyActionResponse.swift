struct CoolifyActionResponse: Decodable {
    let message: String?
    let deploymentUuid: String?

    /// Coolify answers with HTTP 200 when it skips a deployment, and newer versions still include a deployment UUID
    var skippedMessage: String? {
        guard let message else { return nil }
        let isQueued = deploymentUuid != nil && message.hasSuffix("request queued.")
        return isQueued ? nil : message
    }
}
