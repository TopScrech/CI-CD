import ScrechKit

struct CoolifyEnvironmentVariableRowView: View {
    let variable: CoolifyEnvironmentVariable

    var body: some View {
        VStack(alignment: .leading) {
            Text(variable.key)
                .monospaced()

            HStack {
                Text("••••••••")

                if variable.isPreview == true {
                    Text("Preview")
                }

                if variable.isBuildtime ?? true {
                    Text("Build")
                }

                if variable.isRuntime ?? true {
                    Text("Runtime")
                }
            }
            .caption()
            .secondary()
        }
    }
}
