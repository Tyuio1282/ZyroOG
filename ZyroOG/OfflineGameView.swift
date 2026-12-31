
import SwiftUI
import SceneKit

struct OfflineGameView: View {
    @State private var scene = SCNScene()

    var body: some View {
        VStack(spacing: 0) {
            Text("PROJECT ZYRO")
                .font(.largeTitle.bold())
                .padding()

            Text("OFFLINE MODE")
                .font(.headline)
                .foregroundColor(.green)

            SceneView(
                scene: scene,
                options: []
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear {
                createWorld()
            }

            Text("Offline 3D prototype")
                .font(.caption)
                .padding()
        }
        .background(Color.black)
        .foregroundColor(.white)
    }

    private func createWorld() {
        guard scene.rootNode.childNodes.isEmpty else { return }

        scene.background.contents = UIColor(
            red: 0.45,
            green: 0.7,
            blue: 0.95,
            alpha: 1
        )

        let ground = SCNFloor()
        ground.firstMaterial?.diffuse.contents = UIColor.systemGreen

        let groundNode = SCNNode(geometry: ground)
        scene.rootNode.addChildNode(groundNode)

        let player = SCNCapsule(
            capRadius: 0.35,
            height: 1.8
        )
        player.firstMaterial?.diffuse.contents = UIColor.systemBlue

        let playerNode = SCNNode(geometry: player)
        playerNode.position = SCNVector3(0, 0.9, 0)
        scene.rootNode.addChildNode(playerNode)

        let camera = SCNCamera()
        let cameraNode = SCNNode()
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 5, 10)
        cameraNode.eulerAngles = SCNVector3(-0.4, 0, 0)
        scene.rootNode.addChildNode(cameraNode)

        let light = SCNLight()
        light.type = .omni
        light.intensity = 1000

        let lightNode = SCNNode()
        lightNode.light = light
        lightNode.position = SCNVector3(0, 8, 5)
        scene.rootNode.addChildNode(lightNode)
    }
}
