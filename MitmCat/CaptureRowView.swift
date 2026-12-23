import SwiftUI

struct CaptureRowView: View {
    let capture: Capture
    var isFavorite: Bool = false
    var showDate: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center, spacing: 7) {
                MethodBadge(method: capture.method)

                Text(capture.host)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: 6)

                if isFavorite {
                    Image(systemName: "star.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.orange)
                }

                StatusBadge(status: capture.status, hasError: capture.hasError)
            }

            Text(capture.path.isEmpty ? "/" : capture.path)
                .font(.system(size: 12.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .truncationMode(.tail)

            HStack(spacing: 6) {
                if !capture.isHTTPS {
                    Text(capture.scheme.uppercased())
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.orange)
                    metaDot
                }

                Text(showDate ? capture.compactDateTime : capture.shortTime)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(.tertiary)

                metaDot

                Text(capture.formattedDuration)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(capture.durationMs >= 1000 ? .orange : .secondary)

                metaDot

                Text(capture.formattedRespSize)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 4)

                if let tag = capture.shortContentType {
                    ContentTypeBadge(tag: tag)
                }
            }

            if let error = capture.error, !error.isEmpty {
                Text(error)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.red)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.top, 1)
            }
        }
        .padding(.vertical, 3)
    }

    private var metaDot: some View {
        Text("·")
            .font(.caption2)
            .foregroundStyle(.quaternary)
    }
}
