import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum Secao: String, CaseIterable, Identifiable {
    case gerar = "Gerar documento"
    case prontuario = "Prontuário"
    case fila = "Fila de impressão"
    case pacientes = "Pacientes"
    case locais = "Locais de atendimento"
    case modelos = "Modelos"
    case historico = "Histórico"
    case cid = "CID-10"
    case sigtap = "SIGTAP (SUS)"

    var id: Self { self }

    var icone: String {
        switch self {
        case .gerar: return "doc.badge.plus"
        case .prontuario: return "list.clipboard"
        case .fila: return "printer"
        case .pacientes: return "person.2"
        case .locais: return "building.2"
        case .modelos: return "doc.text"
        case .historico: return "clock"
        case .cid: return "stethoscope"
        case .sigtap: return "cross.case"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var armazenamento: Armazenamento
    @State private var secao: Secao? = .gerar

    var body: some View {
        NavigationSplitView {
            List(selection: $secao) {
                ForEach(Secao.allCases) { item in
                    Label(item.rawValue, systemImage: item.icone)
                        .badge(item == .fila ? armazenamento.pendentesNaFila : 0)
                }
                // Backup e impressora rolam junto com a lista. Presos embaixo (altura fixa), eles faziam
                // o conteúdo ficar mais alto que a janela em telas menores ou com texto maior: a logo
                // sumia atrás dos botões da janela e o Google Drive e a Impressora ficavam cortados.
                Section {
                    VStack(alignment: .leading, spacing: 13) {
                        CompactarPastaBotao()
                        SeletorDeImpressora()
                    }
                    // A barra lateral limita cada linha a uma linha de texto; aqui as explicações quebram.
                    .lineLimit(nil)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .fundoSuave(Tema.lateral)
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack(spacing: 11) {
                    // A logo do Orthck (ícone do app).
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Orthck")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.primary)
                        Text("Documentos clínicos")
                            .fonteApp(.legenda)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Tema.lateral)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Tema.borda.opacity(0.75)).frame(height: 1)
                }
            }
            .navigationSplitViewColumnWidth(min: 210, ideal: 230)
        } detail: {
            switch secao ?? .gerar {
            case .gerar: GerarView()
            case .prontuario: ProntuarioView()
            case .fila: FilaImpressaoView()
            case .pacientes: PacientesView()
            case .locais: LocaisView()
            case .modelos: ModelosView()
            case .historico: HistoricoView()
            case .cid: TabelaCodigosView(tabela: .cid10, chaveDoFiltro: "capituloCID").id(Secao.cid)
            case .sigtap: TabelaCodigosView(tabela: .sigtap, chaveDoFiltro: "grupoSIGTAP").id(Secao.sigtap)
            }
        }
        // Ao abrir o app e sempre que ele volta para a frente, acompanha a pasta de modelos.
        // Antes, junta os dados da cópia no Google Drive, se ela mudou em outro computador.
        .task {
            await armazenamento.sincronizarDriveAoVoltar()
            await armazenamento.sincronizar()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task {
                await armazenamento.sincronizarDriveAoVoltar()
                await armazenamento.sincronizar()
            }
        }
        .alert(
            "Atenção",
            isPresented: Binding(get: { armazenamento.erro != nil }, set: { if !$0 { armazenamento.erro = nil } })
        ) {
            Button("OK") { armazenamento.erro = nil }
        } message: {
            Text(armazenamento.erro ?? "")
        }
    }
}

/// Backup na barra lateral: as cópias diárias dos dados e a restauração guiada.
/// (A cópia no Google Drive fica logo abaixo.)
struct CompactarPastaBotao: View {
    @EnvironmentObject private var armazenamento: Armazenamento
    @State private var restaurando = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TituloSecao("Backup", icone: "archivebox.fill")
            Button {
                restaurando = true
            } label: {
                Label("Restaurar uma cópia…", systemImage: "clock.arrow.circlepath")
                    .frame(maxWidth: .infinity)
            }
            .help("Volta os pacientes, locais e histórico para uma das cópias diárias guardadas pelo app")
            Text("Uma cópia dos dados é guardada sozinha todo dia (últimos 30 dias).")
                .fonteApp(.legenda)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            CopiaNaNuvem()
                .padding(.top, 4)
        }
        .sheet(isPresented: $restaurando) {
            RestaurarBackupView()
                .environmentObject(armazenamento)
        }
    }
}

/// Impressora usada pelos botões "Imprimir" (vazia = padrão do sistema).
struct SeletorDeImpressora: View {
    @EnvironmentObject private var armazenamento: Armazenamento
    @AppStorage("impressora") private var impressora = ""
    @State private var filas: [String] = []
    @State private var procurando = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TituloSecao("Impressora", icone: "printer.fill")
            HStack(spacing: 4) {
                Picker("Impressora", selection: $impressora) {
                    Text("Padrão do sistema").tag("")
                    ForEach(opcoes, id: \.self) { fila in
                        Text(Impressao.nomeAmigavel(fila)).tag(fila)
                    }
                }
                .labelsHidden()
                Button {
                    filas = Impressao.impressoras()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Atualizar a lista de impressoras")
            }
            Button {
                procurando = true
            } label: {
                Label("Procurar impressoras…", systemImage: "magnifyingglass")
                    .frame(maxWidth: .infinity)
            }
            .help("Procura impressoras instaladas e na rede, e define a padrão")
            Button(role: .destructive) {
                armazenamento.pararImpressoes(impressora: impressora)
            } label: {
                Label("Parar todas as impressões", systemImage: "stop.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .tint(.red)
            .help("Cancela tudo o que está na fila de impressão do Mac para esta impressora e para a fila do app")
        }
        .onAppear { filas = Impressao.impressoras() }
        .onChange(of: impressora) { fila in
            // A escolhida passa a ser a padrão do Mac na hora (não só ao imprimir).
            guard !fila.isEmpty else { return }
            DispatchQueue.global(qos: .userInitiated).async { _ = Impressao.definirPadrao(fila) }
        }
        .sheet(isPresented: $procurando, onDismiss: { filas = Impressao.impressoras() }) {
            ProcurarImpressorasView()
        }
    }

    /// Mantém na lista a impressora escolhida mesmo se ela estiver desligada ou removida.
    private var opcoes: [String] {
        impressora.isEmpty || filas.contains(impressora) ? filas : filas + [impressora]
    }
}

extension UTType {
    static let documentoWord = UTType(filenameExtension: "docx") ?? .data

    /// .docx e formatos que o macOS converte para .docx (.doc antigo, .rtf, .odt).
    static let modelosImportaveis: [UTType] = {
        let tipos: [UTType?] = [
            documentoWord,
            UTType("com.microsoft.word.doc") ?? UTType(filenameExtension: "doc"),
            UTType.rtf,
            UTType(filenameExtension: "odt"),
        ]
        return tipos.compactMap { $0 }
    }()
}

/// Mostra o painel de abertura de documentos para usar como modelo.
@MainActor
func escolherArquivosDocx(multiplos: Bool) -> [URL] {
    let painel = NSOpenPanel()
    painel.allowedContentTypes = UTType.modelosImportaveis
    painel.allowsMultipleSelection = multiplos
    painel.canChooseDirectories = false
    painel.prompt = "Escolher"
    return painel.runModal() == .OK ? painel.urls : []
}

/// Texto exibido quando uma área está vazia (equivalente simples ao ContentUnavailableView).
struct AvisoVazio: View {
    let titulo: String
    let icone: String
    var mensagem: String = ""
    var botao: String?
    var acao: (() -> Void)?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icone)
                .font(.system(size: 29, weight: .light))
                .foregroundStyle(Tema.destaque)
                .frame(width: 72, height: 72)
                .background(RoundedRectangle(cornerRadius: 20).fill(Tema.destaqueSuave))
            Text(titulo)
                .fonteApp(.titulo)
                .foregroundStyle(.primary)
            if !mensagem.isEmpty {
                Text(mensagem)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }
            if let botao, let acao {
                Button(botao, action: acao)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .padding(.top, 6)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Tema.fundo)
    }
}
