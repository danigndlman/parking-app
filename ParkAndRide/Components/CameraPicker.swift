import SwiftUI
import UIKit

/// The phone's camera, for one picture.
struct CameraPicker: UIViewControllerRepresentable {
    static var isAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }
    @Environment(\.dismiss) private var dismiss
    let taken: (UIImage) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let picker: CameraPicker
        init(_ picker: CameraPicker) { self.picker = picker }

        func imagePickerController(_ controller: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { picker.taken(image) }
            picker.dismiss()
        }

        func imagePickerControllerDidCancel(_ controller: UIImagePickerController) { picker.dismiss() }
    }
}
