# XP Workspace [![Docker Pulls](https://img.shields.io/docker/pulls/aw350m3/vscode-xp-workspace?color=g&style=plastic)](https://hub.docker.com/r/aw350m3/vscode-xp-workspace) [![Latest Version](https://img.shields.io/docker/v/aw350m3/vscode-xp-workspace?color=g&style=plastic)](https://hub.docker.com/r/aw350m3/vscode-xp-workspace/tags?page=1&name=latest)


Данный проект помогает автоматизировать развёртывание рабочего окружения для написания правил на языке XP.

<p align="center">
  <img alt="XP Workspace in action" src="https://user-images.githubusercontent.com/61383585/236648422-aeb606f4-5e65-4914-b804-09b9cc97d399.png">
</p>

При создании рабочего окружения используются проекты:
- [code-server](https://coder.com/docs/code-server/latest/install)
- [open-xp-rules](https://github.com/Security-Experts-Community/open-xp-rules)
- [xp-kbt](https://github.com/vxcontrol/xp-kbt)

## Начало работы

### Требования
Для работы вам понадобится любой современный браузер и актуальная версия [Docker](https://www.docker.com/).

### Запуск
1. Скачайте репозиторий [vscode-xp-workspace](https://github.com/Security-Experts-Community/vscode-xp-workspace).  
Например, через git: `git clone git@github.com:Security-Experts-Community/vscode-xp-workspace.git`
2. В командной оболочке перейдите в папку `vscode-xp-workspace`
3. Выполните команду `docker compose up`.
4. Дождитесь окончания запуска окружения, когда появится надпись ` HTTP server listening on http://0.0.0.0:8080/`
5. Откройте в браузере ссылку http://localhost:3503/?folder=/home/coder/knowledgebase. Вас попросят ввести пароль.
6. Для получения пароля выполните команду:
`docker exec vscode-xp-workspace grep 'password:' /home/coder/.config/code-server/config.yaml`
7. Окружение готово к работе, успехов в исследованиях!

## Производительность

### Apple Silicon (M1/M2/M3/M4)

Образ собирается мульти-арх: на arm64-хосте все компоненты (code-server, .NET, Node) работают нативно, без эмуляции. Только бинарь `xp-kbt` (он поставляется amd64-only) запускается под эмуляцией через `binfmt`+`qemu` — это происходит автоматически в Docker Desktop и OrbStack.

Если что-то не запускается на arm64 — соберите образ под x86_64:
```bash
docker compose build --build-arg BUILDPLATFORM=linux/amd64
# либо
DOCKER_DEFAULT_PLATFORM=linux/amd64 docker compose up --build
```

### Рекомендации для macOS

- **OrbStack** или **Colima** обычно заметно быстрее Docker Desktop на macOS, особенно по файловой системе. Если работа в Docker Desktop ощущается медленной — попробуйте альтернативу.
- Пользовательские данные хранятся в named volume `xp-data` (см. `docker-compose.yml`), а не в bind-mount, потому что bind-mount через VirtioFS на macOS медленный для большого числа мелких файлов.

### Нативный VSCode через Dev Containers

Для лучшего отклика UI можно работать не через браузерный code-server, а через локальный VSCode и расширение Dev Containers. В этом режиме интерфейс VSCode работает нативно на хосте, а все инструменты XP запускаются внутри Linux-контейнера.

1. Установите расширение [Dev Containers](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers) в локальный VSCode.
2. Откройте папку `vscode-xp-workspace` в VSCode.
3. Команда «Dev Containers: Reopen in Container» — VSCode соберёт образ по тому же `Dockerfile` и подключится к нему.

Конфигурация лежит в `.devcontainer/devcontainer.json`.

#### Что делает Dev Container

- Собирает контейнер из того же `Dockerfile`, что используется для `docker compose`.
- Устанавливает расширение `SecurityExpertsCommunity.xp` внутри удалённого VSCode-сервера.
- Настраивает `xpConfig.kbtBaseDirectory` на `/home/coder/xp-kbt`.
- Настраивает `xpConfig.outputDirectoryPath` на `/tmp/vscode-xp`.
- Пробрасывает порт `8080`, на котором доступен `code-server`, если он нужен для отладки.
- Монтирует текущую папку проекта в контейнер как `/workspaces/vscode-xp-workspace`.
- Пробрасывает `~/.gitconfig` и SSH agent хоста, чтобы Git внутри контейнера использовал ваши имя, email и SSH-подпись коммитов.

#### Как работать с правилами

Dev Containers открывает текущую папку репозитория как workspace. Поэтому удобный сценарий такой:

1. Склонируйте или положите базу правил рядом с проектом либо внутрь проекта.
2. Откройте нужную папку с правилами в VSCode уже после подключения к контейнеру.
3. Проверьте, что в настройках workspace указаны:
   - `xpConfig.kbtBaseDirectory`: `/home/coder/xp-kbt`
   - `xpConfig.outputDirectoryPath`: `/tmp/vscode-xp`

Если вы хотите работать с внешней базой правил, откройте её как отдельную папку в VSCode или добавьте в multi-root workspace. Важно, чтобы файлы правил были доступны внутри контейнера; для этого можно использовать bind-mount в `docker-compose.yml` или настройки `workspaceMount` в `.devcontainer/devcontainer.json`.

#### Подпись коммитов в контейнере

Dev Container не копирует приватные ключи внутрь образа. Вместо этого он:

- монтирует `~/.gitconfig` хоста в `/home/coder/.gitconfig` только для чтения;
- пробрасывает SSH agent хоста в контейнер как `/tmp/ssh-agent`;
- задаёт `SSH_AUTH_SOCK=/tmp/ssh-agent` для процессов внутри контейнера.

Такой режим рассчитан на SSH-подпись коммитов. На хосте должны быть настроены параметры Git:

```bash
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
git config --global gpg.format ssh
git config --global commit.gpgsign true
git config --global user.signingkey ~/.ssh/id_ed25519.pub
```

Перед открытием Dev Container убедитесь, что SSH agent запущен и ключ добавлен:

```bash
ssh-add -l
```

Если агент не видит ключ, добавьте его на хосте:

```bash
ssh-add ~/.ssh/id_ed25519
```

После подключения к контейнеру можно проверить подпись тестовым коммитом или командой:

```bash
git config --global --get gpg.format
git config --global --get user.signingkey
ssh-add -l
```

Если вы используете GPG-подпись вместо SSH-подписи, потребуется отдельно пробрасывать `gpg-agent` и сокеты GPG. Текущая конфигурация этого не делает намеренно, чтобы не переносить секреты и не завязываться на разные пути GPG agent в macOS, Linux и Windows.

#### Особенности на macOS и Apple Silicon

Расширение `SecurityExpertsCommunity.xp` само по себе может работать в VSCode на macOS, но внешние инструменты из `xp-kbt` поставляются как Linux-бинарники. macOS не запускает Linux ELF-бинарники напрямую, а на Apple Silicon добавляется несовпадение архитектуры: `xp-kbt` поставляется только как `amd64`.

Dev Container решает эту проблему так:

- VSCode UI работает локально на macOS.
- `SecurityExpertsCommunity.xp` и его серверная часть работают внутри Linux-контейнера.
- `xp-kbt` запускается в Linux-окружении.
- На Apple Silicon `amd64`-часть `xp-kbt` выполняется через `binfmt`+`qemu`; Docker Desktop и OrbStack обычно настраивают это автоматически.

#### Отличия от запуска через браузер

- Через браузер используется `code-server` на http://localhost:3503.
- Через Dev Containers используется локальный VSCode, подключённый к контейнеру.
- Dev Containers обычно быстрее по интерфейсу, потому что нет задержки браузерного WebSocket UI.
- В обоих вариантах используется один и тот же набор инструментов из Docker-образа: `xp-kbt`, .NET, Python, Git и расширение `SecurityExpertsCommunity.xp`.

#### Возможные проблемы

- Если сборка на Apple Silicon падает из-за `xp-kbt`, попробуйте принудительно собрать образ под x86_64:
  ```bash
  DOCKER_DEFAULT_PLATFORM=linux/amd64 docker compose up --build
  ```
- Если расширение не видит `xp-kbt`, проверьте значение `xpConfig.kbtBaseDirectory`.
- Если результаты генерации или проверки не появляются, проверьте `xpConfig.outputDirectoryPath` и права на `/tmp/vscode-xp`.
- Если работа с большим количеством файлов на macOS медленная, попробуйте OrbStack или Colima вместо Docker Desktop.

### Опциональные расширения

Русская локализация и spell-checker по умолчанию **не** устанавливаются (экономия cold-start). Чтобы включить:
```bash
docker compose build --build-arg INSTALL_RU_PACK=true
```
