import XCTest
@testable import SynapseCore

/// Probes behind ADR-007. The first group pins behaviour that ADR-007 relies on;
/// the second covers what it changes.
final class AnchorAndErrorSignTests: XCTestCase {

    private func content(_ id: String, _ text: String) -> SynapseContent {
        SynapseContent(id: id, text: text)
    }

    private struct FixedDistance: SemanticDistanceStrategy {
        let value: Double
        func distance(from: SynapseContent, to: SynapseContent) -> Double { value }
    }

    // MARK: - What the shipped weights and the circuit do today

    /// A fully rotted thread that was just committed scores 1.0 · (1 − 0.6) = 0.4,
    /// exactly the idle anchor's floor. The floor keeps the anchor findable. It has
    /// never promised that the anchor ranks first.
    func testFullyRottedFreshCommitTiesTheIdleAnchorFloor() {
        let start = Date(timeIntervalSince1970: 0)
        let now = Date()
        var drifting = SynapseWeightState(synapseId: "drift", sessionStart: start,
                                          distanceStrategy: FixedDistance(value: 1.0))
        drifting.recomputeRotScore(content: content("drift", "poem"),
                                   lighthouse: content("goal", "optimise"),
                                   driftReference: start, at: now)
        drifting.record(.gitCommit)
        XCTAssertEqual(drifting.rotScore, 1.0, accuracy: 1e-9)

        let anchor = SynapseWeightState(synapseId: "goal", isLighthouse: true, sessionStart: start)
        XCTAssertEqual(anchor.finalWeight(at: now), DecayConstants.lighthouseFloor, accuracy: 1e-9)
        XCTAssertEqual(drifting.finalWeight(at: now), anchor.finalWeight(at: now), accuracy: 1e-3)
    }

    /// The earned floor moves both ways, on the lighthouse's own outcomes (ADR-003).
    func testEarnedFloorRisesAndFallsWithTheLighthousesOwnOutcomes() async {
        func floor(after outcome: Double) async -> (before: Double, after: Double) {
            let circuit = SynapticCircuit(driftSink: { _ in })
            await circuit.register(SynapticNode(synapseID: "goal", prior: .lighthouse()))
            let before = await circuit.lighthouseFloor(for: "goal", isLighthouse: true)
            for _ in 0..<10 {
                _ = await circuit.forwardPass()
                _ = await circuit.backwardPass(observations: ["goal": outcome])
            }
            return (before, await circuit.lighthouseFloor(for: "goal", isLighthouse: true))
        }
        let held = await floor(after: 1.0)
        let failed = await floor(after: 0.0)
        XCTAssertEqual(held.before, 0.32, accuracy: 1e-9)
        XCTAssertGreaterThan(held.after, held.before)
        XCTAssertLessThan(failed.after, failed.before)
    }

    /// Work on other threads does not raise or lower the lighthouse. SynapseManager
    /// scores only the thread that was touched, so today nothing scores the lighthouse.
    /// That is the missing signal in ADR-007, open gap.
    func testAnchorPriorHoldsWhenOnlyOtherThreadsAreObserved() async {
        let circuit = SynapticCircuit(driftSink: { _ in })
        let anchor = SynapticNode(synapseID: "goal", prior: .lighthouse())
        let side = SynapticNode(synapseID: "side", prior: .uninformed)
        await circuit.register(anchor)
        await circuit.register(side)
        await circuit.connect(CircuitEdge(source: anchor.id, target: side.id, weight: 1.0))
        await circuit.connect(CircuitEdge(source: side.id, target: anchor.id, weight: 1.0))

        let start = await circuit.priorMean(for: "goal") ?? 0
        for pass in 0..<500 {
            _ = await circuit.forwardPass()
            _ = await circuit.backwardPass(observations: ["side": pass % 3 == 0 ? 0.2 : 1.0])
        }
        let end = await circuit.priorMean(for: "goal") ?? 0
        XCTAssertEqual(end, start, accuracy: 1e-9)
    }

    // MARK: - What ADR-007 changes

    /// |0.9 − 0.0| and |0.1 − 1.0| are both 0.9. Only the first overpromised.
    func testOnlyOverpromisingSpeedsDecay() {
        var overconfident = SynapticNode(synapseID: "grand")
        overconfident.lastPrediction = 0.9
        overconfident.lastObservation = 0.0
        var modest = SynapticNode(synapseID: "modest")
        modest.lastPrediction = 0.1
        modest.lastObservation = 1.0

        XCTAssertEqual(overconfident.predictionError, modest.predictionError, accuracy: 1e-12)
        XCTAssertEqual(overconfident.overconfidenceDecayMultiplier, 2.08, accuracy: 1e-9)
        XCTAssertEqual(modest.overconfidenceDecayMultiplier, 1.0, accuracy: 1e-12)
    }

    /// Known limit, pinned on purpose: per-event scoring still charges context that
    /// is right about itself. A windowed mean error would make this 1.0.
    func testCalibratedContextStillPaysPerEvent() {
        let outcomes = Array(repeating: 1.0, count: 8) + Array(repeating: 0.0, count: 2)
        let multipliers = outcomes.map { outcome -> Double in
            var node = SynapticNode(synapseID: "calibrated")
            node.lastPrediction = 0.8
            node.lastObservation = outcome
            return node.overconfidenceDecayMultiplier
        }
        let average = multipliers.reduce(0, +) / Double(multipliers.count)
        XCTAssertEqual(average, 1.192, accuracy: 1e-9)
    }

    /// Known limit, pinned on purpose: the collectors record only commits, which
    /// score 1.0, so on that data the overprediction rule never fires.
    func testCommitOnlyDataNeverTriggersOverprediction() async {
        let commit = InteractionEventType.gitCommit.successWeight
        XCTAssertEqual(commit, 1.0)
        let circuit = SynapticCircuit()
        await circuit.register(SynapticNode(synapseID: "a", prior: .lighthouse()))
        for _ in 0..<50 {
            _ = await circuit.forwardPass()
            _ = await circuit.backwardPass(observations: ["a": commit])
            let multiplier = await circuit.overconfidenceDecayMultiplier(for: "a")
            XCTAssertEqual(multiplier, 1.0)
        }
    }

    func testDecayMultiplierIsNeutralBeforeAnyObservation() async {
        let circuit = SynapticCircuit(driftSink: { _ in })
        await circuit.register(SynapticNode(synapseID: "new"))
        let unobserved = await circuit.overconfidenceDecayMultiplier(for: "new")
        let unknown = await circuit.overconfidenceDecayMultiplier(for: "ghost")
        XCTAssertEqual(unobserved, 1.0)
        XCTAssertEqual(unknown, 1.0)
    }

    /// Errors elsewhere may make an anchor less certain. They may not lower it.
    func testErrorsElsewhereDoNotLowerAnAnchor() async {
        let circuit = SynapticCircuit(driftSink: { _ in })
        let anchor = SynapticNode(synapseID: "goal", prior: .lighthouse())
        let side = SynapticNode(synapseID: "side", prior: .uninformed)
        await circuit.register(anchor)
        await circuit.register(side)
        await circuit.connect(CircuitEdge(source: side.id, target: anchor.id, weight: 1.0))
        for _ in 0..<500 {
            _ = await circuit.forwardPass()
            _ = await circuit.backwardPass(observations: ["side": 0.0])
        }
        let mean = await circuit.priorMean(for: "goal") ?? 0
        XCTAssertEqual(mean, 0.8, accuracy: 1e-9)
    }
}
