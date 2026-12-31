import Foundation

struct CoolifyAPIEndpoint {
    static func deploy(_ appUUID: String, domain baseDomain: String) -> URL? {
        URL(string: baseDomain + "/api/v1/applications/\(appUUID)/start")
    }
    
    static func stop(_ appUUID: String, domain baseDomain: String) -> URL? {
        URL(string: baseDomain + "/api/v1/applications/\(appUUID)/stop")
    }
    
    static func restart(_ appUUID: String, domain baseDomain: String) -> URL? {
        URL(string: baseDomain + "/api/v1/applications/\(appUUID)/restart")
    }
    
    static func fetchDeployments(_ appUUID: String, domain baseDomain: String) -> URL? {
        URL(string: baseDomain + "/api/v1/deployments/applications/" + appUUID)
    }
    
    static func deployment(_ deploymentUUID: String, domain baseDomain: String) -> URL? {
        URL(string: baseDomain + "/api/v1/deployments/" + deploymentUUID)
    }
    
    static func cancelDeployment(_ deploymentUUID: String, domain baseDomain: String) -> URL? {
        deployment(deploymentUUID, domain: baseDomain)?.appending(path: "cancel")
    }
    
    static func proj(_ projUUID: String, domain baseDomain: String) -> URL? {
        URL(string: baseDomain + "/api/v1/projects/" + projUUID)
    }
    
    static func fetchProjEnvironments(_ projUUID: String, domain baseDomain: String) -> URL? {
        URL(string: baseDomain + "/api/v1/projects/\(projUUID)/environments")
    }
    
    static func fetchProjects(domain baseDomain: String) -> URL? {
        URL(string: baseDomain + "/api/v1/projects")
    }
    
    static func fetchDatabases(domain baseDomain: String) -> URL? {
        URL(string: baseDomain + "/api/v1/databases")
    }
    
    static func fetchApps(domain baseDomain: String) -> URL? {
        URL(string: baseDomain + "/api/v1/applications")
    }
    
    static func app(_ appUUID: String, domain baseDomain: String) -> URL? {
        URL(string: baseDomain + "/api/v1/applications/" + appUUID)
    }
    
    static func environmentVariables(_ appUUID: String, domain baseDomain: String) -> URL? {
        app(appUUID, domain: baseDomain)?.appending(path: "envs")
    }

    static func openAPI(domain baseDomain: String) -> URL? {
        URL(string: baseDomain + "/openapi.json")
    }
}
