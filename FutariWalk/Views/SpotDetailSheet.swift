import PhotosUI
import SwiftUI
import UIKit

struct SpotDetailSheet: View {
    let spotID: UUID

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var draftName = ""
    @State private var draftMemo = ""
    @State private var draftPhotos: [String] = []
    @State private var draftPhotoKeys: [String] = []
    @State private var originalPhotos: [String] = []
    @State private var createdAt = Date()
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var showLibraryPicker = false
    @State private var showAddMenu = false
    @State private var showCamera = false
    @State private var showDeleteConfirm = false
    @State private var didLoad = false
    @State private var importTask: Task<Void, Never>?
    @State private var sheetClosed = false
    @State private var isSaving = false

    private var cameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.lg) {
                    headerBlock
                    photoSection
                    memoSection
                    deleteButton
                }
                .padding(.horizontal, DS.Space.screen)
                .padding(.vertical, DS.Space.lg)
            }
            .dsScreenCanvas()
            .japaneseNavigationTitle("スポット")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") {
                        closeSheet()
                    }
                    .disabled(isSaving)
                    .accessibilityIdentifier("button_spot_close")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        save()
                    }
                    .disabled(isSaving)
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("button_spot_save")
                }
            }
            .photosPicker(
                isPresented: $showLibraryPicker,
                selection: $pickerItems,
                maxSelectionCount: 6,
                matching: .images
            )
            .onChange(of: pickerItems) { _, items in
                importTask?.cancel()
                importTask = Task { await importPickerItems(items) }
            }
            .confirmationDialog("写真を追加", isPresented: $showAddMenu, titleVisibility: .visible) {
                Button("写真ライブラリから選ぶ") {
                    showLibraryPicker = true
                }
                if cameraAvailable {
                    Button("カメラで撮る") {
                        showCamera = true
                    }
                }
                Button("キャンセル", role: .cancel) {}
            }
            .confirmationDialog("このスポットを削除しますか？", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("削除", role: .destructive) {
                    closeSheet()
                    model.deleteSpot(id: spotID)
                }
                Button("キャンセル", role: .cancel) {}
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraImagePicker { image in
                    appendPhoto(image)
                }
                .ignoresSafeArea()
            }
            .onAppear(perform: loadDraftIfNeeded)
            .onDisappear {
                guard !Self.keepsDraftOnDisappear(showCamera: showCamera, showLibraryPicker: showLibraryPicker) else { return }
                closeSheet(dismissAfter: false)
            }
        }
        .interactiveDismissDisabled(isSaving)
        .presentationDetents([.large])
        .presentationBackground(DS.ColorToken.canvas)
        .statusToast()
        .accessibilityIdentifier("sheet_spot_detail")
    }

    private var headerBlock: some View {
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            TextField("スポット名", text: $draftName)
                .font(DS.FontToken.sectionTitle)
                .foregroundStyle(DS.ColorToken.textPrimary)
                .padding(.horizontal, DS.Space.md)
                .padding(.vertical, DS.Space.sm)
                .background(DS.ColorToken.groupedFill)
                .clipShape(DS.continuousRect(DS.Radius.md))
                .disabled(isSaving)
                .accessibilityIdentifier("field_spot_name")

            Text(Self.recordedAtText(createdAt))
                .font(DS.FontToken.caption)
                .foregroundStyle(DS.ColorToken.textTertiary)
                .accessibilityIdentifier("label_spot_recorded_at")
        }
    }

    private var photoSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.sm) {
            Text("写真")
                .font(DS.FontToken.caption)
                .foregroundStyle(DS.ColorToken.textTertiary)

            if !draftPhotos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DS.Space.sm) {
                        ForEach(draftPhotos, id: \.self) { fileName in
                            photoThumb(fileName)
                        }
                    }
                }
                .accessibilityIdentifier("list_spot_photos")
            }

            Button {
                showAddMenu = true
            } label: {
                Label("写真を追加", systemImage: "plus")
                    .font(DS.FontToken.cardTitle)
                    .foregroundStyle(DS.ColorToken.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, DS.Space.sm)
                    .background(DS.ColorToken.groupedFill)
                    .clipShape(DS.continuousRect(DS.Radius.md))
            }
            .buttonStyle(.plain)
            .disabled(isSaving)
            .accessibilityIdentifier("button_spot_add_photo")
        }
    }

    private func photoThumb(_ fileName: String) -> some View {
        ZStack(alignment: .topTrailing) {
            Group {
                SpotPhotoView(fileName: fileName, photoStore: model.photoStore)
            }
            .frame(width: 148, height: 112)
            .clipShape(DS.continuousRect(DS.Radius.md))

            Button {
                removePhoto(fileName)
            } label: {
                Image(systemName: "xmark")
                    .font(.japanese(size: 10, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(Color(hex: 0x141416).opacity(0.55))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(6)
            .disabled(isSaving)
            .accessibilityIdentifier("button_spot_delete_photo")
            .accessibilityLabel("写真を削除")
        }
    }

    private var memoSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.sm) {
            Text("メモ")
                .font(DS.FontToken.caption)
                .foregroundStyle(DS.ColorToken.textTertiary)

            ZStack(alignment: .topLeading) {
                TextEditor(text: $draftMemo)
                    .font(DS.FontToken.body)
                    .foregroundStyle(DS.ColorToken.textPrimary)
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, DS.Space.sm)
                    .padding(.vertical, DS.Space.xs)
                    .frame(minHeight: 108)
                    .disabled(isSaving)
                    .accessibilityIdentifier("field_spot_memo")
            }
            .background(DS.ColorToken.groupedFill)
            .clipShape(DS.continuousRect(DS.Radius.md))
        }
    }

    private var deleteButton: some View {
        Button("このスポットを削除") {
            showDeleteConfirm = true
        }
        .disabled(isSaving)
        .font(DS.FontToken.cardTitle)
        .foregroundStyle(Color(hex: 0xC2410C))
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.Space.sm)
        .accessibilityIdentifier("button_spot_delete")
    }

    private func loadDraftIfNeeded() {
        guard !didLoad, let spot = model.snapshot.spots.first(where: { $0.id == spotID }) else { return }
        draftName = spot.name
        draftMemo = spot.memo
        draftPhotos = spot.photoFileNames
        draftPhotoKeys = spot.photoKeys
        originalPhotos = spot.photoFileNames
        createdAt = spot.createdAt
        didLoad = true
    }

    private func save() {
        guard var spot = model.snapshot.spots.first(where: { $0.id == spotID }) else {
            dismiss()
            return
        }
        let trimmedName = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        spot.name = trimmedName.isEmpty ? FavoriteSpot.defaultName : trimmedName
        spot.memo = draftMemo.trimmingCharacters(in: .whitespacesAndNewlines)
        spot.photoFileNames = draftPhotos
        spot.photoKeys = draftPhotoKeys
        isSaving = true
        Task {
            let saved = await model.updateSpotAndWait(spot)
            isSaving = false
            guard saved else { return }
            originalPhotos = draftPhotos
            sheetClosed = true
            importTask?.cancel()
            dismiss()
        }
    }

    static func keepsDraftOnDisappear(showCamera: Bool, showLibraryPicker: Bool) -> Bool {
        showCamera || showLibraryPicker
    }

    private func closeSheet(dismissAfter: Bool = true) {
        guard !isSaving else { return }
        sheetClosed = true
        importTask?.cancel()
        discardUnsavedPhotos()
        if dismissAfter {
            dismiss()
        }
    }

    private func discardUnsavedPhotos() {
        let extras = SpotPhotoDraft.unsaved(draft: draftPhotos, original: originalPhotos)
        model.discardSpotPhotos(extras)
    }

    private func appendPhoto(_ image: UIImage) {
        guard !sheetClosed, !isSaving, !Task.isCancelled else { return }
        Task {
            let allowed = await model.requestPhotoUpload(spotID: spotID)
            guard allowed, !sheetClosed, !isSaving else { return }
            do {
                let fileName = try model.saveSpotPhoto(image)
                draftPhotos.append(fileName)
                draftPhotoKeys.append("")
            } catch {
                model.statusMessage = "写真を保存できませんでした"
            }
        }
    }

    private func removePhoto(_ fileName: String) {
        guard !isSaving else { return }
        if let index = draftPhotos.firstIndex(of: fileName) {
            draftPhotos.remove(at: index)
            if draftPhotoKeys.indices.contains(index) {
                draftPhotoKeys.remove(at: index)
            }
        }
        if !originalPhotos.contains(fileName) {
            model.discardSpotPhotos([fileName])
        }
    }

    private func importPickerItems(_ items: [PhotosPickerItem]) async {
        for item in items {
            let closed = await MainActor.run { sheetClosed }
            guard !Task.isCancelled, !closed else { return }
            if let data = try? await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                await MainActor.run {
                    appendPhoto(image)
                }
            }
        }
        await MainActor.run {
            pickerItems = []
        }
    }

    private static func recordedAtText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateFormat = "M月d日 HH:mm"
        return formatter.string(from: date)
    }
}

private struct CameraImagePicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onImage: onImage, dismiss: dismiss)
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onImage: (UIImage) -> Void
        let dismiss: DismissAction

        init(onImage: @escaping (UIImage) -> Void, dismiss: DismissAction) {
            self.onImage = onImage
            self.dismiss = dismiss
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            dismiss()
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage {
                onImage(image)
            }
            dismiss()
        }
    }
}
