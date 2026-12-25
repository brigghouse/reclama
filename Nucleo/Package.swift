// swift-tools-version: 6.0
// Paquete local con la lógica de Acuse: plazos, plantillas, directorio de empresas, registro,
// avisos y copias. Solo depende de Foundation, así que se prueba en Linux (trabajo
// `nucleo-linux` del flujo `ci`). La app lo enlaza como paquete local (ver API-NUCLEO.md).
import PackageDescription

let package = Package(
    name: "AcuseNucleo",
    defaultLocalization: "es",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "AcuseNucleo", targets: ["AcuseNucleo"])
    ],
    targets: [
        .target(name: "AcuseNucleo"),
        .testTarget(name: "AcuseNucleoTests", dependencies: ["AcuseNucleo"]),
    ]
)
