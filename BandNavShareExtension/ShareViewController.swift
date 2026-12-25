import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
    private let cardView = UIView()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()
    private var didStartProcessing = false

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !didStartProcessing else { return }
        didStartProcessing = true
        Task {
            await processSharedItem()
        }
    }

    private func setupUI() {
        view.backgroundColor = UIColor.black.withAlphaComponent(0.45)

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = UIColor.secondarySystemBackground
        cardView.layer.cornerRadius = 18
        view.addSubview(cardView)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.startAnimating()

        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "Membuka BandNav..."
        titleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLabel.textAlignment = .center

        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        subtitleLabel.text = "Membaca tautan tujuan dari Maps"
        subtitleLabel.font = .systemFont(ofSize: 13)
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.textAlignment = .center
        subtitleLabel.numberOfLines = 2

        let stack = UIStackView(arrangedSubviews: [spinner, titleLabel, subtitleLabel])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 10
        cardView.addSubview(stack)

        NSLayoutConstraint.activate([
            cardView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            cardView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            cardView.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -48),
            cardView.widthAnchor.constraint(greaterThanOrEqualToConstant: 240),

            stack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -20)
        ])
    }

    private func processSharedItem() async {
        guard let rawText = await extractSharedPayload(),
              let launchURL = await buildBandNavURL(from: rawText) else {
            await MainActor.run {
                spinner.stopAnimating()
                titleLabel.text = "Tautan tidak dikenali"
                subtitleLabel.text = "Bagikan lokasi langsung dari Google Maps atau Apple Maps."
            }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await MainActor.run {
                extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
            }
            return
        }

        await MainActor.run {
            let opened = openHostApp(with: launchURL)
            if !opened {
                UIPasteboard.general.string = rawText
                titleLabel.text = "Tautan disalin"
                subtitleLabel.text = "Buka BandNav lalu tempel tautan untuk mulai navigasi."
            }
            extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
        }
    }

    private func extractSharedPayload() async -> String? {
        guard let items = extensionContext?.inputItems as? [NSExtensionItem] else {
            return nil
        }

        for item in items {
            guard let providers = item.attachments else { continue }
            for provider in providers {
                if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                    if let url = await loadURL(from: provider) {
                        return url.absoluteString
                    }
                }
            }
            for provider in providers {
                if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                    if let text = await loadText(from: provider), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        return text
                    }
                }
            }
        }
        return nil
    }

    private func loadURL(from provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { item, _ in
                if let url = item as? URL {
                    continuation.resume(returning: url)
                } else if let str = item as? String, let url = URL(string: str) {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func loadText(from provider: NSItemProvider) async -> String? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { item, _ in
                continuation.resume(returning: item as? String)
            }
        }
    }

    private func buildBandNavURL(from rawText: String) async -> URL? {
        let candidate = MapsURLParser.firstURLString(in: rawText) ?? rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.isEmpty else { return nil }

        // Try direct coordinate parsing first (fast, offline-friendly).
        if let parsed = MapsURLParser.parse(candidate) {
            return makeCoordinateURL(parsed, fallbackName: extractTitleHint(from: rawText, excluding: candidate))
        }

        // Fallback: pass raw URL/text to main app so it can resolve shortlinks with full network budget.
        var components = URLComponents()
        components.scheme = "bandnav"
        components.host = "navigate"
        var queryItems = [URLQueryItem(name: "url", value: candidate)]
        if let titleHint = extractTitleHint(from: rawText, excluding: candidate) {
            queryItems.append(URLQueryItem(name: "name", value: titleHint))
        }
        components.queryItems = queryItems
        return components.url
    }

    private func makeCoordinateURL(_ parsed: MapsURLParser.Result, fallbackName: String?) -> URL? {
        var components = URLComponents()
        components.scheme = "bandnav"
        components.host = "navigate"
        var items = [
            URLQueryItem(name: "lat", value: String(parsed.coordinate.latitude)),
            URLQueryItem(name: "lng", value: String(parsed.coordinate.longitude))
        ]
        if let name = parsed.label ?? fallbackName {
            items.append(URLQueryItem(name: "name", value: name))
        }
        components.queryItems = items
        return components.url
    }

    private func extractTitleHint(from fullText: String, excluding urlString: String) -> String? {
        let cleaned = fullText
            .replacingOccurrences(of: urlString, with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let firstLine = cleaned.split(whereSeparator: \.isNewline).first else {
            return nil
        }
        let line = String(firstLine).trimmingCharacters(in: .whitespacesAndNewlines)
        return line.isEmpty ? nil : line
    }

    // Traverses the UIResponder chain and uses the iOS 18-compatible open(_:options:completionHandler:) API.
    @discardableResult
    private func openHostApp(with url: URL) -> Bool {
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication {
                application.open(url, options: [:], completionHandler: nil)
                return true
            }
            responder = current.next
        }
        return false
    }
}
