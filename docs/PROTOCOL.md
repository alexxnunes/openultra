# Especificação do Protocolo BLE — Ultra5 / MActivePro (NJJ / JieLi)

Documento gerado a partir de capturas reais do **Ultra5** (`XX:XX:XX:XX:XX:XX`, firmware `NJ-FAP-2.0.4`, hardware `FAP`, `Modalias: bluetooth:v05D6p000Ad0240` — Zhuhai JieLi) via `njjLog`, `logcat` e `btsnoop`.

> [!NOTE]
> Todos os dados abaixo foram validados em 669/669 frames reais (`0` falhas de checksum) e cruzados com os payloads JSON que o próprio app MActivePro envia para `api.microwear.com`.

---

## 1. Serviços e Canais BLE (GATT)

Serviços anunciados pelo Ultra5 (`bluetoothctl info <MAC>`):
- **`000001ff-3c17-d293-8e48-14fe2e4da212`** — Serviço principal NJJ/Realtek-compatível (canal de comandos `BC`)
- **`0000ae00-0000-1000-8000-00805f9b34fb`** — Serviço JieLi
- **`fe010000-1234-5678-abcd-00805f9b34fb`** — Serviço vendor-specific auxiliar
- **`cc353442-be58-4ea2-876e-11d8d6976366`** — Serviço vendor-specific auxiliar

Handles ATT observados no `btsnoop`:
| Handle | Operação ATT | Função |
|---|---|---|
| `0x0062` | Write Command (`0x52`) | App → Relógio (comandos `BC` e blocos `BC C9 02`) |
| `0x0064` | Notification (`0x1B`) | Relógio → App (respostas e telemetria `BC .. 03`) |
| `0x0065` | Write Request (`0x12`) | CCCD (`0x2902`) para habilitar notificações em `0x0064` |

*(Próxima etapa de verificação: listar os UUIDs exatos das características ligadas aos handles `0x0062` e `0x0064` conectando via BlueZ/`bleak`.)*

---

## 2. Formato do Frame (`BC`)

```text
+------+------+------+------+--------------------+----------+
| 0xBC | CMD  | DIR  | LEN  | PAYLOAD (LEN bytes)| CHECKSUM |
+------+------+------+------+--------------------+----------+
  1B     1B     1B     1B           LEN B             1B
```

- **Byte 0**: `0xBC` (magic)
- **Byte 1 (`CMD`)**: opcode do comando
- **Byte 2 (`DIR`)**:
  - `0x01`: Consulta / leitura (App → Relógio)
  - `0x02`: Escrita / configuração (App → Relógio)
  - `0x03`: Resposta / notificação (Relógio → App)
- **Byte 3 (`LEN`)**: tamanho do payload em bytes (`0..255`)
- **Último byte (`CHECKSUM`)**: `sum(PAYLOAD) & 0xFF` (soma simples mod 256 **apenas dos bytes do payload**)

---

## 3. Catálogo de Opcodes Validados

### Identificação, Relógio e Sistema
| CMD | Direção | Descrição | Exemplo / Formato |
|---|---|---|---|
| `0x3C` | `01 → 03` | Modelo / Hardware ID | `BC3C0303 464150 D7` → ASCII `"FAP"` |
| `0x3E` | `01 → 03` | Versão de firmware | `BC3E030C 4E4A2D4641502D322E302E34 BB` → `"NJ-FAP-2.0.4"` |
| `0x41` | `02` | Perfil do usuário | `01`(sexo) `AA`(170cm) `46`(70kg) `24`(idade 36) `0F 05 C607`(15/05/1990) `00` |
| `0x43` | `02` | Sincronizar data/hora | `uint32 LE` Unix timestamp ajustado pelo fuso local |
| `0x48` | `01 → 03` | Bateria | `BC480305 2A 24 0E 00 00 5C` → byte 0 = `%` (`0x2A`=42%), byte 3/4 = carga (`0`) |
| `0x49` | `02` | Meta diária de passos | `uint32 LE` (`10270000` = `10.000` passos) |
| `0x4E` | `01 → 03` | Configurações gerais (200B) | Snapshot de preferências do relógio |
| `0x79` | `01 → 03` | Capacidades (`BleDeviceFun`, 56B) | `uint16 LE[0..3]`: `lcdHeight=294`, `lcdWidth=240`, `previewHeight=189`, `previewWidth=160` + flags |
| `0x83` | `02` | Nome do usuário | ASCII (`4F70656E556C747261` = `"OpenUltra"`) |
| `0x84` | `01 → 03` | Chave / ID de sessão (`4B`) | `BC840304 ...` |
| `0xDA` | `02` | Sinalização de conexão/estado | `BCDA02010101` / `BCDA02010000` |

### Dados de Saúde e Atividade (Validados contra `cmdID 2203` e `2403`)
| CMD | Direção | Payload | Estrutura decodificada |
|---|---|---|---|
| `0x51` | `03` (push) | `16B` | Tempo real (`4 × uint32 LE`): passos, distância/passos acumulados, calorias, etc. |
| `0x69` | `01 → 03` | `20B` | Totais do dia (`4 × uint32 LE` + `4B`):<br>- `[0..3]`: **passos** (`0x024C` = `588`)<br>- `[4..7]`: **calorias × 10** (`0xCE` = `206` → `20 kcal`)<br>- `[8..11]`: **distância em dm/0.1m** (`0x0AB8` = `2744` → `0.27 km`)<br>- `[12..15]`: **FC atual/média** (`0x56` = `86 bpm`) |
| `0x66` | `01 → 03` | `132B` | Resumo completo do dia (totais + meta `10000` + distribuição horária) |
| `0x4A` | `01 → 03` | `96B` | Passos por intervalo de 30 min (`48 × uint16 LE` = 24h) |
| `0x4F` | `01 → 03` | variável | **Histórico de sono**:<br>- `[0..3]`: `uint32 LE` (aux/rem/awake)<br>- `[4..7]`: `uint32 LE` **sono leve (min)** (`0x0112` = `274`)<br>- `[8..11]`: `uint32 LE` **sono profundo (min)** (`0x00B4` = `180`)<br>- `[12..15]`: `uint32 LE` `startTime` (Unix local)<br>- `[16..19]`: `uint32 LE` `endTime` (Unix local)<br>- `[20..]`: pares `(tipo, duração_min)` — `0x00` acordado/pré, `0x01` leve, `0x02` profundo |
| `0x5F` / `0x60` | `01 → 03` | `48B` | Série diária em 48 slots de 30 min (Batimentos / SpO2) |
| `0x6B` | `01 → 03` | `96B` | Série diária em 48 pares de 30 min (Pressão arterial) |

### Clima
| CMD | Direção | Payload | Descrição |
|---|---|---|---|
| `0x53` | `02` | `2B` | Temperatura / condição atual |
| `0x52` | `02` | `112B` | Previsão de 7 dias (`7 × 16B`: dia, condição, máx, mín, pressão, vento, etc.) |

---

## 4. Protocolo de Mostradores (Smartfaces / `BCSDIAL`)

### Estrutura do arquivo `.bin` (`176007729796471.bin`)
- **Header (`0x0000`)**: ASCII `"BCSDIAL"` + timestamp (`"20251009173407\0"`)
- **Tamanho interno (`0x0040`)**: `uint32 LE` = `tamanho_total - 4` (`0x0006CC40` = `445.504`)
- **Footer (últimos 4 bytes)**: ASCII `"BCBC"` (`42 43 42 43`)
- Sem criptografia detectada no contêiner.

### Fluxo BLE de envio (`NjjPushHelperFactory → Realtek/protocolo antigo`)
1. `BC 72 03 02 <rem_lo> <rem_hi> <chk>`: relógio apaga blocos de flash (`28 → 0`).
2. `AA 21 00 00 F0 F0 F0 F0`: comando auxiliar de controle enviado pelo app.
3. `BC D1 03 01 02 02`: relógio pronto para transferência.
4. `BC C8 03 07 01 <fileSize:u32 LE> <totalPkts:u16 LE> <chk>`: confirmação de início (`445.508` bytes, `1.937` pacotes de ~230B).
5. `BC C9 02 ...`: envio dos blocos de dados via Write Command em `0x0062` *(falta capturar 1 frame `BC C9 02` sem truncar para confirmar o cabeçalho do índice de pacote)*.
6. `BC CA 03 03 00 00 00 00`: confirmação de conclusão com sucesso.


---

## 5. Hardware, Memória e Atualização de Firmware (OTA)

### Identificação de Hardware (Ultra5)
- **Fabricante do SoC:** Zhuhai JieLi Technology (`Modalias: bluetooth:v05D6p000Ad0240`)
- **Hardware / Projeto:** `FAP` (`projectno: "464150"`, `devicePlan: 8`, `planType: 1`)
- **Firmware atual:** `NJ-FAP-2.0.4` (mais recente na API Microwear: `updateFlag: -1`)
- **Display:** LCD `240 × 294` px (`lcdType: 0`), preview de mostrador `160 × 189` px
- **Sensores e recursos reportados via `0x79` (`BleDeviceFun`):**
  - FC (`supportHr=7`), Pressão (`supportBp=7`), SpO2 (`supportBo2=7`), ECG (`supportEcg=1`), Temperatura (`supportTemp=1`), Sono, Chamada BT (`supportBtPhone=true`), Clima (`supportWeather=true`), Alarmes (`4` slots), Lembrete sedentarismo/água/remédios, Saúde feminina, Buscar celular/relógio, Mostrador customizado (`isSupportCustomDial=true`), Vídeo/Animação (`isVideo=true`), Galeria de mostradores (`supportDialLibrary=true`).
- **Características GATT confirmadas ao vivo no Open Ultra:**
  - Serviço principal: `000001ff-3c17-d293-8e48-14fe2e4da212`
  - **Write:** `ff02` (`Write Without Response`)
  - **Notify:** `ff03`

### Memória (Flash / Uso)
- O firmware `NJ-FAP-2.0.4` **não expõe um comando BLE de "RAM livre / Flash total"** no protocolo `BC`.
- Ele opera com **partições fixas em SPI NOR Flash** (padrão JieLi + `libjl_fatfs.so`).
- No envio de mostrador, o relógio apaga blocos de **16 KB** sob demanda e reporta a contagem regressiva em `BC 72 03`:
  - Exemplo real: mostrador `176007729796471.bin` (`445.508` bytes ≈ `435 KB`) → apagou **`28` blocos** (`28 × 16 KB = 448 KB`, exato `ceil(445508 / 16384)`).
- Isso significa que **o espaço de mostrador customizado é sobrescrito por partição dedicada** (não acumula lixo de mostradores antigos), com folga comprovada de pelo menos **448 KB** para mostradores animados.

### Atualização de Firmware (OTA)
- **Verificação de versão (nuvem Microwear):** `POST http://api.microwear.com/api/` com `cmdID: 5305`, `hardwareInfo: "hardwareInfo=464150&lcd=0&toolVersion=null"`, `dfuVersion: "NJ-FAP-2.0.4"`.
- **Canal de gravação OTA:** O Ultra5 expõe o serviço JieLi **`0000ae00-0000-1000-8000-00805f9b34fb`** e o APK usa as libs oficiais JieLi (`libjl_auth.so`, `libjl_ota_auth.so`, `libjl_crc.so`), compatíveis com o protocolo **JieLi RCSP / OTA** (arquivos `.ufw`).
- **Recomendação de segurança:** Nunca gravar firmware sem verificar o `projectno` (`464150` / `FAP`), a versão e o checksum/autenticação JieLi (`libjl_ota_auth`), para evitar brick.

---

## 6. Estrutura Binária das Smartfaces (`BCSDIAL`)

Decodificada a partir do arquivo real `176007729796471.bin` (`445.508` bytes):

```text
0x0000..0x0015 : Magic ASCII "BCSDIAL20251009173407\0"
0x0016         : Versão (0x01)
0x0020..0x0021 : ID / CRC16 (0x2C5E)
0x0022..0x0025 : uint32 LE = tamanho da tabela de widgets (0x60 = 96B = 6 × 16B)
0x0026..0x0029 : uint32 LE = tamanho da tabela de imagens (0x444 = 1092B = 91 × 12B)
0x0040..0x0043 : uint32 LE = tamanho total sem footer (445.504 = fileSize - 4)
0x0100..0x015F : Tabela de widgets (16 bytes/widget: tipo, img_start_idx, x, y, count, ...)
0x0160..0x05A3 : Tabela de imagens (12 bytes/imagem: width:u16, height:u16, rel_off:u32, fmt:u32)
0x05A4..end-4  : Dados das imagens:
                 - Background / frames 240x294: [0x00, 0x00, len:u16 BE] + JPEG JFIF puro (FF D8 ... FF D9), alinhado a 4B!
                 - Dígitos / Preview com transparência: tabela de offsets por linha (height × 4B) + RLE 16-bit RGB565.
end-4..end     : Footer ASCII "BCBC" (42 43 42 43)
```

> **Destaque:** Os fundos/frames de `240×294` são **JPEG JFIF padrão sem criptografia** (validado extraindo `img[0]`: `5.397` bytes, `FF D8 FF E0 ... FF D9`), e os dígitos suportam deduplicação de offset para economizar Flash.
