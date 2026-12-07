import Foundation

/// Where the oracle files are (ProPresenter's own boxes, read with `SlidesCore`'s `FitOracle`).
/// They hold copyrighted text: tests print only locations and numbers.
public enum OracleFiles {
    /// The gitignored folder of `*.slides.json` files, or nil where it isn't on the machine.
    public static let folder = LocalFiles.url(env: "ORACLE_DIR", default: "local/oracle")

    /// Round 1's boxes from ProPresenter (`Test.pro`, Synodal text only), committed with the
    /// spike; nil if that file has gone.
    public static let roundOneFile: URL? = {
        let file = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("spikes/fit/boxes.json")
        return FileManager.default.fileExists(atPath: file.path) ? file : nil
    }()
}
