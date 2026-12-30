import Foundation
import Observation
import os

@MainActor
@Observable
final class PreviewModel {
    enum State {
        case idle
        case running(PreviewStage)
        case ready(DemoPreview)
        case cancelled
        case failed(String)
    }

    private(set) var state: State = .idle
    private(set) var selectedID: UUID?
    @ObservationIgnored private let generator: any PreviewGenerating
    @ObservationIgnored private var operationID: UUID?
    @ObservationIgnored private var task: Task<Void, Never>?

    init(generator: any PreviewGenerating = SyntheticPreviewGenerator()) {
        self.generator = generator
    }

    deinit { task?.cancel() }

    func select(_ id: UUID?) {
        guard id != selectedID else { return }
        invalidate()
        selectedID = id
        state = .idle
    }

    @discardableResult
    func generate(for id: UUID) -> Task<Void, Never> {
        select(id)
        invalidate()
        let operation = UUID()
        operationID = operation
        state = .running(.writing)
        let generator = generator
        let task = Task { [weak self] in
            do {
                let preview = try await generator.generate { [weak self] stage in
                    await self?.update(stage, asset: id, operation: operation)
                }
                self?.complete(.ready(preview), asset: id, operation: operation)
            } catch is CancellationError {
                self?.complete(.cancelled, asset: id, operation: operation)
            } catch {
                self?.complete(.failed(error.localizedDescription), asset: id, operation: operation)
            }
        }
        self.task = task
        return task
    }

    func cancel() {
        invalidate()
        state = .cancelled
    }

    private func invalidate() {
        operationID = nil
        task?.cancel()
        task = nil
    }

    private func owns(asset: UUID, operation: UUID) -> Bool {
        selectedID == asset && operationID == operation
    }

    private func update(_ stage: PreviewStage, asset: UUID, operation: UUID) {
        guard owns(asset: asset, operation: operation) else { return }
        state = .running(stage)
    }

    private func complete(_ result: State, asset: UUID, operation: UUID) {
        guard owns(asset: asset, operation: operation) else { return }
        let signposter = PreviewInstrumentation.signposter
        let interval = signposter.beginInterval("Publish Preview State", id: signposter.makeSignpostID())
        defer { signposter.endInterval("Publish Preview State", interval) }
        state = result
        operationID = nil
        task = nil
    }
}
