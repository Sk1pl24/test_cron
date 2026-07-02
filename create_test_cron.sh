#!/bin/bash
#
# create_test_cron.sh
#
# Скрипт создаёт файл /etc/cron.d/test_cron с заданием cron,
# которое каждые 5 минут записывает время своего запуска
# в файл /tmp/runtime.txt
#
# Автор: решение тестового задания
# Использование: sudo ./create_test_cron.sh

set -euo pipefail

CRON_FILE="/etc/cron.d/test_cron"
RUNTIME_FILE="/tmp/runtime.txt"

# 1. Проверка, что скрипт запущен от root
if [[ $EUID -ne 0 ]]; then
    echo "Ошибка: скрипт должен быть запущен с правами root (используйте sudo)." >&2
    exit 1
fi

# 2. Проверка, что директория /etc/cron.d существует
if [[ ! -d /etc/cron.d ]]; then
    echo "Ошибка: директория /etc/cron.d не найдена. Убедитесь, что установлен cron/vixie-cron/cronie." >&2
    exit 1
fi

# 3. Создание файла задания cron
#    Формат /etc/cron.d/ отличается от crontab -e тем, что после
#    расписания обязательно указывается пользователь, от имени
#    которого выполняется команда.
#    Символ % в командах cron имеет спецназначение (перенос строки),
#    поэтому он экранируется как \%.
cat > "$CRON_FILE" <<'EOF'
# /etc/cron.d/test_cron
# Тестовое задание: каждые 5 минут записывает время запуска в /tmp/runtime.txt
*/5 * * * * root echo "$(date '+\%Y-\%m-\%d \%H:\%M:\%S')" >> /tmp/runtime.txt
EOF

# 4. Установка корректных прав доступа
#    /etc/cron.d требует владельца root:root и права 644,
#    иначе демон cron может игнорировать файл (зависит от настроек безопасности).
chown root:root "$CRON_FILE"
chmod 644 "$CRON_FILE"

echo "Файл $CRON_FILE успешно создан:"
echo "----------------------------------------"
cat "$CRON_FILE"
echo "----------------------------------------"

# 5. Создание файла для записи результатов (если ещё не существует)
#    Отдельные права не нужны: задание выполняется от root,
#    а стандартных прав 644 (root:root) достаточно для записи.
touch "$RUNTIME_FILE"
chown root:root "$RUNTIME_FILE"
chmod 644 "$RUNTIME_FILE"

# 6. Проверка и перезапуск службы cron, чтобы гарантированно подхватить новое задание
if systemctl list-unit-files 2>/dev/null | grep -qE '^cron\.service'; then
    SERVICE_NAME="cron"
elif systemctl list-unit-files 2>/dev/null | grep -qE '^crond\.service'; then
    SERVICE_NAME="crond"
else
    SERVICE_NAME=""
fi

if [[ -n "$SERVICE_NAME" ]]; then
    echo "Перезапуск службы $SERVICE_NAME..."
    systemctl restart "$SERVICE_NAME"
    systemctl is-active --quiet "$SERVICE_NAME" && \
        echo "Служба $SERVICE_NAME активна." || \
        echo "Внимание: служба $SERVICE_NAME не активна, проверьте вручную." >&2
else
    echo "Внимание: служба cron/crond не найдена автоматически. Перезапустите её вручную при необходимости." >&2
fi

echo ""
echo "Готово. Через 5 минут проверьте содержимое: cat $RUNTIME_FILE"
