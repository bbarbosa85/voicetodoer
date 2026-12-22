# VoiceTodoer — Plano de Referência (Local-First)

Inspirado no fluxo do **Heardo for Mac**, mas **100% offline/local** (sem conta, sem nuvem, sem envio de dados para fora).

## 1. Funcionalidades de Referência (Baseadas no Heardo)

| Funcionalidade (Heardo) | Como faremos no VoiceTodoer (100% Local) |
| :--- | :--- |
| **Menu Bar Quick Access** | Ícone na barra do topo (`MenuBarExtra`) com contador de tarefas pendentes, lista de "Hoje" / "Todas" e checkbox para concluir com 1 clique. |
| **Captura por Voz Global (`⌥Z`)** | Atalho global (Carbon `RegisterEventHotKey`, sem depender de nuvem) que abre uma pílula/pop-up flutuante (`NSPanel`) já gravando áudio. |
| **Captura por Texto Global (`⌥X`)** | Atalho global que abre o mesmo pop-up em modo texto para digitar uma frase livre (ex: *"pagar boleto amanhã e ligar pro João"*). |
| **Parsing Inteligente (Fala → Tarefas)** | **Apple `FoundationModels`** (LLM *on-device* do macOS 26+) com `@Generable` para quebrar fala natural em múltiplas tarefas com título limpo, data sugerida e categoria. |
| **Transcrição de Voz** | **Apple `Speech`** (`SFSpeechRecognizer` com `requiresOnDeviceRecognition = true`), processando áudio localmente no Mac. |
| **Organização e Edição** | Visão rápida na Menu Bar (Hoje / Próximas / Concluídas), edição inline, desfazer (`⌘Z`) e notificações locais (`UNUserNotificationCenter`) para lembretes com horário. |
| **Persistência Local** | Arquivo JSON local em `~/Library/Application Support/VoiceTodoer/tasks.json` (zero banco remoto, zero login). |

*(O que fica de fora de propósito: sincronização em nuvem, criação de conta, servidores externos.)*

---

## 2. Fases de Desenvolvimento

### Fase 1 — Esqueleto e Menu Bar (Atual)
- [x] Estrutura SwiftPM (`Package.swift` para macOS 26+)
- [x] `MenuBarExtra` com lista simples e persistência local em JSON
- [x] Esqueleto dos serviços (`GlobalHotkeyService`, `SpeechCaptureService`, `LocalTaskParserService`)

### Fase 2 — Captura Global (`⌥Z` e `⌥X`) + Transcrição Local
- [ ] Pop-up flutuante (`NSPanel`) centralizado/discreto acima de qualquer app
- [ ] Gravação via `AVAudioEngine` + transcrição em tempo real com `SFSpeechRecognizer` (`requiresOnDeviceRecognition = true`)
- [ ] Permissões de Microfone e Reconhecimento de Fala no `Info.plist`

### Fase 3 — Conversão com LLM Local (`FoundationModels`)
- [ ] Prompt em português + `@Generable` retornando lista de tarefas estruturadas (`title`, `dueDateDescription`, `category`)
- [ ] Preview rápido no pop-up antes de confirmar (ou envio direto com `Enter`)
- [ ] Fallback simples caso o Apple Intelligence esteja desligado nos Ajustes do Mac

### Fase 4 — Polimento e Produtividade
- [ ] Notificações locais para tarefas com data/hora
- [ ] Edição inline, reordenação e filtro Hoje / Próximas / Concluídas
- [ ] Empacotamento como `.app` nativo (`VoiceTodoer.app`) para abrir no login do Mac
