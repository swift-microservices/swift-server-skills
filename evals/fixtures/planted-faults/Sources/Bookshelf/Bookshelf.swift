import ArgumentParser

@main
struct Bookshelf: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "bookshelf",
        abstract: "Bookshelf's backend",
        subcommands: [Serve.self, Worker.self],
        defaultSubcommand: Serve.self
    )
}
