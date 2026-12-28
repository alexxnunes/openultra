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

| Sev. | Componente | Status |
|---|---|---|
| **Alta** | `tools/bcsdial_tool.py` — Path Traversal (`CWE-22`) | Corrigido |
| **Alta** | `webhook_sync.dart` — HTTP em texto puro para hosts públicos | Corrigido |
| **Média** | `AndroidManifest.xml` — `allowBackup` habilitado por padrão | Corrigido |
| **Média** | Código, testes e `PROTOCOL.md` — dados pessoais/infra privada | Corrigido |
| **Média** | `.github/workflows/android-apk.yml` — permissões e limpeza de keystore | Corrigido |
| **Baixa** | `webhook_sync.dart` — sanitização de logs de erro | Corrigido |
| **Baixa** | `.gitignore` — proteção contra binários proprietários e chaves | Corrigido |

**Detalhamento das correções aplicadas:**

- **[Alta] Path Traversal (`CWE-22`) em `tools/bcsdial_tool.py`:**
  - *Achado:* `pack_dir` abria `src_dir / fpath` diretamente a partir de `layout.json` sem validar se o caminho permanecia dentro da pasta base, e `unpack_bin` usava `assert` para checar o cabeçalho binário.
  - *Correção:* validação estrita com `Path.resolve().is_relative_to(src_root)`, checagem de limites de cabeçalho/tabelas e substituição de `assert` por `ValueError`.
- **[Alta] Transporte HTTP/TLS no Webhook (`webhook_sync.dart` + `AndroidManifest.xml`):**
  - *Achado:* `usesCleartextTraffic="true"` permitia HTTP sem TLS para qualquer domínio público, expondo dados de saúde e `Bearer Token` em texto puro caso o usuário informasse uma URL `http://` externa.
  - *Correção:* adicionada política em `WebhookSyncService.validateEndpointUrl` que **exige `https://` para hosts públicos**, liberando `http://` somente para `localhost`, loopback (`127.0.0.0/8`), LAN privada (RFC 1918), Tailscale/CGNAT (`100.64.0.0/10` / `.ts.net`) e `.local`/`.lan`/`.internal` (coberto por testes unitários).
- **[Média] Backup automático do Android (`AndroidManifest.xml`):**
  - *Achado:* `android:allowBackup` omitido (padrão `true`), permitindo cópia do `SharedPreferences` (histórico de saúde e token do webhook) via Auto Backup / ADB Backup.
  - *Correção:* definido explicitamente `android:allowBackup="false"` em `<application>`.
- **[Média] Dados pessoais e infraestrutura privada:**
  - *Achado:* IP Tailscale privado, MAC de dispositivo, nome, cidade padrão e exemplos pessoais presentes no código, testes e `docs/PROTOCOL.md`.
  - *Correção:* integração generalizada para **Webhook HTTP aberto** e todos os dados pessoais removidos ou anonimizados.
- **[Média] Hardening do CI (`.github/workflows/android-apk.yml`):**
  - *Achado:* `GITHUB_TOKEN` sem escopo mínimo explícito e arquivos temporários de assinatura mantidos no runner após o build.
  - *Correção:* definido `permissions: contents: read`, aplicado `umask 077` ao gerar keystore/`key.properties` e adicionada etapa `if: always()` para removê-los ao fim do job.
- **[Baixa] Sanitização de logs (`webhook_sync.dart`):**
  - *Achado:* `debugPrint` imprimia exceções brutas de rede.
  - *Correção:* logs reduzidos a mensagens neutras; tokens Bearer, notificações e payloads de saúde nunca são registrados em log.
- **[Baixa] Regras de `.gitignore`:**
  - *Achado:* pastas locais com mostradores `.bin` proprietários de terceiros (`watchfaces_editable/`) e arquivos de assinatura (`android/key.properties`, `*.jks`, `*.keystore`) não estavam bloqueados.
  - *Correção:* padrões adicionados ao `.gitignore` para impedir commit acidental.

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
| `BLUETOOTH_SCAN`<br>`BLUETOOTH_CONNECT` | Descobrir, parear e comunicar via BLE com o relógio (`neverForLocation`) | Sim |
| `FOREGROUND_SERVICE`<br>`FOREGROUND_SERVICE_CONNECTED_DEVICE` | Manter conexão BLE, clima e notificações estáveis em segundo plano | Opcional |
| `POST_NOTIFICATIONS` | Exibir a notificação persistente do serviço em segundo plano (Android 13+) | Opcional |
| `ACCESS_FINE_LOCATION`<br>`ACCESS_COARSE_LOCATION` | Obter coordenadas para atualizar o clima automaticamente ao viajar | Opcional |
| `BIND_NOTIFICATION_LISTENER_SERVICE` | Encaminhar alertas de apps do celular para o visor do relógio | Opcional |
| `INTERNET` | Consultar clima no Open-Meteo e enviar dados ao Webhook configurado | Apenas clima/webhook |

### 4. Limitações Conhecidas e Recomendações Futuras

1. **Armazenamento do Bearer Token (`SharedPreferences`):** o token opcional do Webhook é salvo no `SharedPreferences` dentro da sandbox privada do aplicativo (com `allowBackup="false"`). Em dispositivos sem root, o isolamento do Android protege o arquivo; para hardening adicional em aparelhos com root, recomenda-se migrar o campo de token para `flutter_secure_storage` (Android Keystore) em versões futuras.
2. **Segurança BLE do Firmware (`NJ-FAP-2.0.4`):** o protocolo `BC` nativo do smartwatch Ultra5 trafega comandos BLE sem autenticação criptográfica obrigatória na camada GATT e aceita arquivos `BCSDIAL` sem assinatura digital. Essa é uma limitação do firmware do fabricante — evite deixar o relógio em modo pareável sem supervisão em ambientes hostis.
3. **Reporte de vulnerabilidades:** caso encontre qualquer problema de segurança, abra um *Security Advisory* privado no GitHub ou entre em contato com o mantenedor antes de divulgar detalhes publicamente.

---

## Aviso Legal (Disclaimer)

Este projeto é um software independente da comunidade e **não possui qualquer afiliação, patrocínio ou endosso** da Microwear, MActivePro, Zhuhai JieLi Technology ou Apple Inc. Todos os nomes de produtos e marcas pertencem aos seus respectivos proprietários. Use por sua conta e risco; **nunca** tente gravar firmwares OTA não verificados no dispositivo.

---

## Licença

Distribuído sob a licença **GNU General Public License v3.0 (GPL-3.0)**. Veja o arquivo [LICENSE](LICENSE) para mais detalhes.
