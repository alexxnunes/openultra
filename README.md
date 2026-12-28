# Open Ultra

App companion **open-source** (local-first, sem anúncios e sem nuvem proprietária) escrito em **Flutter + Kotlin** para smartwatches **Ultra5 / Ultra5 Pro** baseados no protocolo BLE **`BC` (MActivePro / NJJ / Zhuhai JieLi)**.

Desenvolvido a partir de engenharia reversa validada em capturas reais (`btsnoop` / `logcat`), o Open Ultra substitui aplicativos fechados oferecendo controle completo sobre dados de saúde, mostradores customizados (`BCSDIAL`), notificações, clima aberto e exportação via **Webhook HTTP/JSON**.

---

## Sumário

- [Hardware e Protocolo Suportados](#hardware-e-protocolo-suportados)
- [Funcionalidades](#funcionalidades)
- [Integração Aberta via Webhook / HTTP Sync](#integração-aberta-via-webhook--http-sync)
- [Smartfaces (`BCSDIAL`) e CLI Python](#smartfaces-bcsdial-e-cli-python)
- [Arquitetura do Projeto](#arquitetura-do-projeto)
- [Como Compilar, Rodar e Testar](#como-compilar-rodar-e-testar)
- [Auditoria de Segurança e Privacidade](#auditoria-de-segurança-e-privacidade)
- [Aviso Legal (Disclaimer)](#aviso-legal-disclaimer)
- [Licença](#licença)

---

## Hardware e Protocolo Suportados

> **Importante:** Existem diversos smartwatches no mercado com visual "Ultra" e nomes parecidos, mas com chips e protocolos BLE completamente diferentes. O Open Ultra funciona com dispositivos compatíveis com o protocolo **`BC` (MActivePro / NJJ)**.

| Item | Especificação Validada |
|---|---|
| **Modelo testado** | Ultra5 / Ultra5 Pro (`FAP`) |
| **SoC** | Zhuhai JieLi (`Modalias: bluetooth:v05D6p000Ad0240`) |
| **Firmware validado** | `NJ-FAP-2.0.4` |
| **Display** | LCD `240 × 294` px (preview `160 × 189` px) |
| **Serviço GATT principal** | `000001ff-3c17-d293-8e48-14fe2e4da212` |
| **Características BLE** | Write `ff02` (`Write Without Response`) • Notify `ff03` |
| **Especificação completa** | [docs/PROTOCOL.md](docs/PROTOCOL.md) |

Outros modelos que usam MActivePro com o serviço `000001ff-...` podem conectar parcialmente; caso queira contribuir com suporte a outro firmware ou resolução de tela, utilize o **Console BLE** interno do app e abra uma issue com os frames anonimizados.

---

## Funcionalidades

- **Saúde e Atividade 100% locais:** leitura de bateria, passos, calorias, distância, batimentos cardíacos (BPM), SpO₂, pressão arterial e histórico de sono (leve/profundo), incluindo séries de 30 minutos (48 intervalos/dia) e histórico salvo no aparelho.
- **Hub de Bem-Estar:** acompanhamento de metas, sono, métricas vitais e histórico diário local.
- **Clima Automático sem API Key:** integração direta com [Open-Meteo](https://open-meteo.com/) via HTTPS, com suporte opcional a GPS do celular ou cidade fixa e cache offline.
- **Notificações Android em tempo real:** serviço nativo `NotificationListenerService` + `ForegroundService` (`connectedDevice`) para espelhar WhatsApp, chamadas, SMS, Telegram, Instagram, e-mail e outros apps direto para o relógio.
- **Estúdio de Smartfaces (`BCSDIAL`):** renderização HD com supersampling, RGB565, RLE com anti-aliasing (`op=2`), JPEG YUV 4:2:0 (`fmt=3`), widgets nativos (hora, temperatura ao vivo, passos, BPM, bateria, atalhos de toque) e envio via BLE com acompanhamento de progresso.
- **Webhook / Sync HTTP Aberto:** envio automático ou manual em JSON (`open-ultra.health.v1`) para qualquer servidor próprio, Home Assistant, n8n, Node-RED ou backend em LAN/Tailscale.
- **Console de Protocolo `BC`:** inspetor ao vivo de frames RX/TX com validação de checksum (`sum(payload) & 0xFF`).

---

## Integração Aberta via Webhook / HTTP Sync

O Open Ultra não depende de nenhum servidor central. Em **Ajustes → Webhook / Sync HTTP**, você pode apontar o app para qualquer endpoint HTTP que aceite `POST application/json`:

- **Compatível com:** Home Assistant (Webhooks), n8n, Node-RED, FastAPI/Node/Go self-hosted, Grafana/InfluxDB, Supabase ou servidores pessoais via **LAN / Tailscale**.
- **Autenticação opcional:** se um **Bearer Token** for informado, o app envia `Authorization: Bearer <token>`.
- **Confiabilidade offline:** fila local persistente (até 30 dias, deduplicada por data), debounce para agrupar rajadas de pacotes BLE e sincronização em lote do histórico (até 30 dias).
- **Exportação manual:** mesmo sem configurar nenhum endpoint, você pode visualizar e copiar o JSON completo diretamente na tela.

### Formato do Payload — Snapshot Diário (`open-ultra.health.v1`)

```json
{
  "schema_version": "open-ultra.health.v1",
  "source": "open-ultra",
  "captured_at": "2026-12-28T12:00:00.000Z",
  "device": {
    "alias": "Ultra5 Pro",
    "name": "Ultra5",
    "mac": "AA:BB:CC:DD:EE:FF",
    "model": "FAP",
    "firmware": "NJ-FAP-2.0.4",
    "capabilities": {
      "lcd_width": 240,
      "lcd_height": 294
    }
  },
  "battery": {
    "level_percent": 82,
    "is_charging": false
  },
  "activity": {
    "steps": 6420,
    "calories_kcal": 285.4,
    "distance_km": 4.72,
    "heart_rate_bpm": 74
  },
  "series_30min": {
    "steps": [0, 0, 120, "... (48 valores)"],
    "heart_rate_bpm": [62, 64, 71, "... (48 valores)"],
    "spo2_percent": [98, 99, 0, "... (48 valores)"],
    "blood_pressure": [
      { "systolic": 120, "diastolic": 80 }
    ]
  },
  "sleep": [
    {
      "light_minutes": 260,
      "deep_minutes": 175
    }
  ],
  "profile": {
    "is_male": true,
    "height_cm": 175,
    "weight_kg": 75,
    "birth_year": 1995,
    "birth_month": 1,
    "birth_day": 1
  }
}
```

### Formato do Payload — Histórico em Lote (`Enviar histórico`)

Envia um array JSON (`[ ... ]`) com até 30 registros diários consolidados (`date`, `device_mac`, `steps`, `calories_kcal`, `distance_km`, `heart_rate_bpm`, `sleep_total_minutes`, `sleep_deep_minutes`, `sleep_light_minutes`, séries de 30 min, `source: "open-ultra"` e `profile`).

---

## Smartfaces (`BCSDIAL`) e CLI Python

Além do gerador embutido no app, o repositório inclui a ferramenta aberta [`tools/bcsdial_tool.py`](tools/bcsdial_tool.py) (requer Python 3 + Pillow) para desempacotar e empacotar mostradores `.bin` no formato `BCSDIAL`:

```bash
# Instalar Pillow
pip install pillow

# Desempacotar um mostrador .bin em layout.json + PNGs editáveis
python3 tools/bcsdial_tool.py unpack meu_mostrador.bin pasta_editavel/

# Reempacotar após editar imagens ou posições no layout.json
python3 tools/bcsdial_tool.py pack pasta_editavel/ novo_mostrador.bin
```

> **Direitos autorais:** Não inclua mostradores `.bin` proprietários extraídos de apps/galerias de terceiros em pull requests. As pastas `watchfaces_editable/` e `assets/dials/bins/*` são ignoradas pelo `.gitignore`.

---

## Arquitetura do Projeto

```text
open-ultra/
├── lib/
│   ├── main.dart                      # Bootstrap, ciclo de vida e navegação principal
│   ├── protocol/
│   │   ├── bc_frame.dart              # Framing BC (magic, opcode, direção, checksum)
│   │   ├── bc_parser.dart             # Parsers e builders validados de opcodes BC
│   │   ├── watch_models.dart          # Modelos tipados e schema open-ultra.health.v1
│   │   └── bcsdial.dart               # Compilador/empacotador binário BCSDIAL
│   ├── ble/
│   │   └── ultra_ble_service.dart     # Driver BLE (flutter_blue_plus), reconexão, sync e OTA de faces
│   ├── integrations/
│   │   ├── health_storage.dart        # Persistência local de saúde e preferências
│   │   ├── wellness_storage.dart      # Persistência local de bem-estar
│   │   ├── weather_service.dart       # Cliente Open-Meteo (HTTPS, sem API key)
│   │   └── webhook_sync.dart          # Cliente genérico Webhook HTTP/JSON com fila offline
│   ├── platform/
│   │   └── android_bridge.dart        # MethodChannel/EventChannel para serviços nativos
│   └── ui/                            # Telas Flutter (Dashboard, Smartfaces, Bem-Estar, Relógio, Ajustes, Webhook, Console BLE)
├── android/app/src/main/kotlin/dev/openultra/open_ultra/
│   ├── MainActivity.kt                # Bridge nativa (GPS sob demanda e controle dos serviços)
│   ├── UltraKeepAliveService.kt       # Foreground Service (connectedDevice)
│   └── UltraNotificationListener.kt   # Encaminhamento local de notificações para o relógio
├── tools/
│   └── bcsdial_tool.py                # CLI aberta para unpack/pack de watchfaces BCSDIAL
├── docs/
│   └── PROTOCOL.md                    # Especificação detalhada do protocolo BC e formato BCSDIAL
├── test/
│   ├── bc_protocol_test.dart          # Testes unitários do protocolo BC e BCSDIAL
│   └── webhook_sync_test.dart         # Testes de validação de URL, fila offline e persistência
└── .github/workflows/
    └── android-apk.yml                # CI automatizado (analyze, test e build APK release)
```

---

## Como Compilar, Rodar e Testar

### Pré-requisitos
- **Flutter** (canal `stable`, Dart SDK `^3.14.3`)
- **Java 21** e **Android SDK** (para build Android)

### Comandos locais

```bash
# Instalar dependências
flutter pub get

# Análise estática
flutter analyze

# Executar testes unitários
flutter test

# Gerar APK de release
flutter build apk --release
```

### Assinatura de Release (opcional)
Crie o arquivo `android/key.properties` (ignorado pelo `.gitignore`):

```properties
storePassword=SUA_SENHA_KEYSTORE
keyPassword=SUA_SENHA_CHAVE
keyAlias=seu_alias
storeFile=open-ultra-release.jks
```

No GitHub Actions (`.github/workflows/android-apk.yml`), configure os secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` e `ANDROID_KEY_PASSWORD`.

---

## Auditoria de Segurança e Privacidade

Antes da preparação para código aberto, foi conduzida uma **auditoria completa de segurança e privacidade** cobrindo código Dart (`lib/`), código nativo Android (`android/`), `AndroidManifest.xml`, workflow de CI (`.github/workflows/android-apk.yml`), ferramenta CLI (`tools/bcsdial_tool.py`), documentação (`docs/PROTOCOL.md`) e testes (`test/`).

### 1. Achados Identificados e Corrigidos na Auditoria

| Severidade | Componente | Achado | Correção Aplicada |
|---|---|---|---|
| **Alta** | `tools/bcsdial_tool.py` | **Path Traversal (`CWE-22`)** ao empacotar `layout.json` não confiável (`src_dir / fpath` sem validação de diretório base) e uso de `assert` para validação binária. | Validação estrita com `Path.resolve().is_relative_to(src_root)` em `pack_dir`, verificação de limites de cabeçalho/tabelas em `unpack_bin` e substituição de `assert` por `ValueError`. |
| **Alta** | `lib/integrations/webhook_sync.dart` + `AndroidManifest.xml` | `android:usesCleartextTraffic="true"` habilitava HTTP sem TLS para qualquer domínio público, permitindo envio acidental de dados de saúde e `Bearer Token` em texto puro na internet. | Adicionada política de transporte na camada de aplicação (`WebhookSyncService.validateEndpointUrl`): **HTTPS é obrigatório para hosts públicos**; HTTP sem TLS é permitido **somente** para `localhost`, loopback (`127.0.0.0/8`), redes privadas RFC 1918 (`10/8`, `172.16/12`, `192.168/16`), Tailscale/CGNAT RFC 6598 (`100.64/10`), `.local`, `.lan`, `.internal` e `.ts.net`. Coberto por testes unitários. |
| **Média** | `android/app/src/main/AndroidManifest.xml` | `android:allowBackup` omitido (padrão `true` no Android), permitindo que Auto Backup / ADB Backup copiasse `SharedPreferences` contendo histórico de saúde e token do webhook. | Definido explicitamente `android:allowBackup="false"` no `<application>`. |
| **Média** | Código, testes e `docs/PROTOCOL.md` | Dados pessoais e de infraestrutura privada hardcoded (IP Tailscale privado, MAC real de relógio, nome pessoal, cidade pessoal padrão e data de nascimento em fixture de teste/doc). | Integração refatorada para **Webhook HTTP genérico**, todos os dados pessoais/IPs removidos e anonimizados em código, testes e documentação. |
| **Média** | `.github/workflows/android-apk.yml` | Permissões padrão do `GITHUB_TOKEN` não restringidas explicitamente e artefatos temporários de keystore/propriedades não removidos após o build. | Adicionado `permissions: contents: read`, `umask 077` ao materializar `key.properties`/keystore e etapa `if: always()` para remover os arquivos de assinatura ao final do job. |
| **Baixa** | `lib/integrations/webhook_sync.dart` | Logs de erro (`debugPrint`) imprimiam a exceção bruta de rede. | Mensagens de log sanitizadas; tokens Bearer, notificações e payloads de saúde nunca são impressos em logs. |
| **Baixa** | `.gitignore` | Pastas locais contendo `.bin` proprietários de terceiros (`watchfaces_editable/`) e arquivos de assinatura (`android/key.properties`, `*.jks`) não estavam explicitamente bloqueadas. | Regras adicionadas ao `.gitignore` para impedir commit acidental de binários proprietários ou chaves de assinatura. |

### 2. Modelo de Privacidade e Rede

O Open Ultra segue o princípio **local-first**:

- **Zero telemetria / Zero analytics / Zero crash reporters / Zero nuvem do fabricante.**
- **Apenas 2 conexões de rede externas possíveis:**
  1. **Open-Meteo (`https://api.open-meteo.com` e `https://geocoding-api.open-meteo.com`)** — somente para buscar previsão do tempo (opcional; pode ser desativado em Ajustes).
  2. **Webhook HTTP configurado pelo próprio usuário** — desativado por padrão; só envia dados quando você informa explicitamente uma URL.
- **Notificações:** `UltraNotificationListener.kt` lê título/texto da notificação apenas em memória e encaminha diretamente ao relógio via BLE, sem gravar em disco nem enviar para a internet.

### 3. Transparência de Permissões Android

| Permissão | Finalidade | Obrigatória? |
|---|---|---|
| `BLUETOOTH_SCAN` (`neverForLocation`) / `BLUETOOTH_CONNECT` | Descobrir, parear e comunicar via BLE com o relógio | Sim |
| `FOREGROUND_SERVICE` / `FOREGROUND_SERVICE_CONNECTED_DEVICE` | Manter conexão BLE, clima e notificações estáveis em segundo plano | Opcional (configurável em Ajustes) |
| `POST_NOTIFICATIONS` | Exibir a notificação persistente do serviço em segundo plano (Android 13+) | Opcional |
| `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` | Obter coordenadas para atualizar o clima automaticamente ao viajar | Opcional (pode usar cidade fixa) |
| `BIND_NOTIFICATION_LISTENER_SERVICE` | Encaminhar alertas de apps do celular para o visor do relógio | Opcional (habilitada manualmente pelo usuário nas Configurações do Android) |
| `INTERNET` | Consultar clima no Open-Meteo e enviar dados ao Webhook configurado | Apenas para clima/webhook |

### 4. Limitações Conhecidas e Recomendações Futuras

1. **Armazenamento do Bearer Token (`SharedPreferences`):** o token opcional do Webhook é salvo no `SharedPreferences` dentro da sandbox privada do aplicativo (com `allowBackup="false"`). Em dispositivos sem root, o isolamento do Android protege o arquivo; para hardening adicional em aparelhos com root, recomenda-se migrar o campo de token para `flutter_secure_storage` (Android Keystore) em versões futuras.
2. **Segurança BLE do Firmware (`NJ-FAP-2.0.4`):** o protocolo `BC` nativo do smartwatch Ultra5 trafega comandos BLE sem autenticação criptográfica obrigatória na camada GATT e aceita arquivos `BCSDIAL` sem assinatura digital. Essa é uma limitação do firmware do fabricante — evite deixar o relógio em modo pareável sem supervisão em ambientes hostis.
3. **Atenção ao publicar um repositório Git existente:** caso este repositório tenha histórico anterior privado contendo commits antigos com IP pessoal ou MAC em `docs/PROTOCOL.md`, **higienize o histórico Git** (ex.: via `git filter-repo` ou criando um commit inicial limpo em um novo repositório público) antes de mudar a visibilidade no GitHub para público.
4. **Reporte de vulnerabilidades:** caso encontre qualquer problema de segurança, abra um *Security Advisory* privado no GitHub ou entre em contato com o mantenedor antes de divulgar detalhes publicamente.

---

## Aviso Legal (Disclaimer)

Este projeto é um software independente da comunidade e **não possui qualquer afiliação, patrocínio ou endosso** da Microwear, MActivePro, Zhuhai JieLi Technology ou Apple Inc. Todos os nomes de produtos e marcas pertencem aos seus respectivos proprietários. Use por sua conta e risco; **nunca** tente gravar firmwares OTA não verificados no dispositivo.

---

## Licença

Distribuído sob a licença **GNU General Public License v3.0 (GPL-3.0)**. Veja o arquivo [LICENSE](LICENSE) para mais detalhes.
