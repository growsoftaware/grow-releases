# Grow

Instaladores do app desktop Grow (Windows e macOS).

## Como instalar

**Windows**: abra o PowerShell (menu Iniciar → digite "PowerShell"), cole a linha abaixo e aperte Enter:

```powershell
irm https://raw.githubusercontent.com/growsoftaware/grow-releases/main/install.ps1 | iex
```

**macOS (Apple Silicon)**: abra o Terminal, cole a linha abaixo e aperte Enter:

```sh
curl -fsSL https://raw.githubusercontent.com/growsoftaware/grow-releases/main/install.sh | sh
```

O comando baixa a última versão, confere o arquivo, instala e abre o Grow. Para atualizar, é só rodar o mesmo comando de novo.

Instale por esses comandos, e não baixando o arquivo pelo navegador: os instaladores ainda não são assinados, e o navegador faz o Windows (SmartScreen) e o macOS (Gatekeeper) barrarem o arquivo baixado.

Os dados são atualizados sozinhos ao abrir a nova versão. O que mudou em cada versão está na página de [Releases](../../releases).
