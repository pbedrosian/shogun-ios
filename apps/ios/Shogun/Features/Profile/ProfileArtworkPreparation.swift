import ImageIO
import UIKit

struct ProfileArtworkCrop: Sendable {
    var zoom: CGFloat = 1
    // Pan is expressed relative to the available overflow in each direction.
    var horizontal: CGFloat = 0
    var vertical: CGFloat = 0

    func overflow(image: CGSize, frame: CGSize) -> CGSize {
        let scale = max(frame.width / image.width, frame.height / image.height) * zoom
        return CGSize(
            width: max(0, (image.width * scale - frame.width) / 2),
            height: max(0, (image.height * scale - frame.height) / 2))
    }

    func imageFrame(image: CGSize, in frame: CGSize) -> CGRect {
        let excess = overflow(image: image, frame: frame)
        return CGRect(
            x: excess.width * (horizontal - 1), y: excess.height * (vertical - 1),
            width: frame.width + excess.width * 2, height: frame.height + excess.height * 2)
    }
}

extension ProfileArtworkSlot {
    var aspect: CGFloat { self == .photo ? 1 : 2.5 }
}

enum ProfileArtworkPreparation {
    enum Failure: Error { case unreadable, tooLarge }

    nonisolated static func thumbnail(_ data: Data) throws -> CGImage {
        let options =
            [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1800,
            ] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options)
        else { throw Failure.unreadable }
        return thumbnail
    }

    /// Drawing the crop into a fresh JPEG strips original metadata, including location.
    nonisolated static func prepare(
        _ thumbnail: CGImage, slot: ProfileArtworkSlot, crop: ProfileArtworkCrop
    ) throws -> Data {
        let size =
            slot == .photo ? CGSize(width: 320, height: 320) : CGSize(width: 900, height: 360)
        let limit = slot == .photo ? 98_304 : 163_840
        let imageSize = CGSize(width: thumbnail.width, height: thumbnail.height)
        let frame = crop.imageFrame(image: imageSize, in: size)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            context.cgContext.setFillColor(CGColor(gray: 1, alpha: 1))
            context.cgContext.fill(CGRect(origin: .zero, size: size))
            UIImage(cgImage: thumbnail).draw(in: frame)
        }
        for quality in [0.86, 0.72, 0.56, 0.40, 0.24] {
            if let jpeg = image.jpegData(compressionQuality: quality), jpeg.count <= limit {
                return jpeg
            }
        }
        throw Failure.tooLarge
    }
}
