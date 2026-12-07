import ArgumentParser

/// Never runs through `run()`: the report needs the network, which the
/// synchronous auxiliary path cannot await, so `main.swift` handles the
/// `.pins` dispatch case itself. This type only declares the command.
struct PinsCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "pins",
        abstract: "Compare the dotnet tools pinned in your repos with the newest on NuGet.",
        discussion: """
            Reads dotnet-tools.json (repo root or .config/) in the folders listed in \
            dotnetRepoRoots, two levels deep, and shows which pins are behind. Nothing \
            is archived or changed: a pin is updated by a pull request in its own repo.

            EXAMPLES:
              brewinator config set dotnetRepoRoots ~/Repos
              brewinator pins
            """
    )
}
