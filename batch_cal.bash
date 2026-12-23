#!/usr/bin/env bash
set -euo pipefail

# === НАСТРОЙКИ ===
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKER_SCRIPT="${SCRIPT_DIR}/calc_varian.bash"
SUMMARY_FILE="${SCRIPT_DIR}/all_varian.txt"
# =================

INPUT_FILE="${1:-}"

if [[ -z "$INPUT_FILE" ]]; then
    echo "Ошибка: укажите путь к файлу с числами." >&2
    echo "Пример запуска: $0 numbers.txt" >&2
    exit 1
fi

if [[ ! -f "$INPUT_FILE" ]]; then
    echo "Ошибка: файл '$INPUT_FILE' не найден." >&2
    exit 1
fi

if [[ ! -x "$WORKER_SCRIPT" ]]; then
    echo "Ошибка: скрипт '$WORKER_SCRIPT' не найден или не имеет прав на запуск (chmod +x)." >&2
    exit 1
fi

# Очищаем итоговый файл перед новым запуском
: > "$SUMMARY_FILE"

line_num=0
# Читаем файл построчно (конструкция || [[ -n "$line" ]] гарантирует чтение последней строки без переноса \n)
while IFS= read -r line || [[ -n "$line" ]]; do
    ((line_num++))

    # Пропускаем пустые строки и строки-комментарии (#)
    [[ -z "${line// /}" || "$line" =~ ^[[:space:]]*# ]] && continue

    # Убираем символ возврата каретки \r (на случай, если файл создавался в Windows)
    line="${line//$'\r'/}"

    # Разбиваем строку на массив чисел по пробелам/табуляции
    read -ra nums <<< "$line"

    {
        echo "=========================================="
        echo "Строка #${line_num}: ${nums[*]}"
        echo "=========================================="
        "$WORKER_SCRIPT" "${nums[@]}"
        echo ""
    } | tee -a "$SUMMARY_FILE"

done < "$INPUT_FILE"

echo "Обработка завершена! Общий лог сохранён в: $SUMMARY_FILE"
