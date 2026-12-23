#!/usr/bin/env bash
set -euo pipefail

# === НАСТРОЙКИ ===
# Путь к выходному файлу (по умолчанию varian.txt в директории запуска скрипта)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUTPUT_FILE="${SCRIPT_DIR}/varian.txt"
# =================

if [[ $# -lt 2 ]]; then
    echo "Ошибка: передайте минимум 2 числа." >&2
    echo "Пример использования: $0 10 5 2 8" >&2
    exit 1
fi

# Проверка, что все аргументы — корректные числа (целые или дробные)
for arg in "$@"; do
    if ! [[ "$arg" =~ ^-?[0-9]+([.][0-9]+)?$ ]]; then
        echo "Ошибка: '$arg' не является числом." >&2
        exit 1
    fi
done

N=$#               # Количество чисел
K=$((N - 1))       # Количество операций
TOTAL_BITS=$((K * 2))
MAX_MASK=$(( (1 << TOTAL_BITS) - 1 ))

# Генерируем все битовые маски операторов в Bash (00 -> +, 01 -> -, 10 -> *, 11 -> /)
# и передаём их в awk для быстрого перебора всех порядков вычислений (перестановок 1..K)
{
    for ((mask = 0; mask <= MAX_MASK; mask++)); do
        ops_str=""
        for ((i = 0; i < K; i++)); do
            shift_bits=$(( (K - 1 - i) * 2 ))
            code=$(( (mask >> shift_bits) & 3 ))
            case $code in
                0) ops_str+="+" ;;
                1) ops_str+="-" ;;
                2) ops_str+="*" ;;
                3) ops_str+="/" ;;
            esac
        done
        echo "$ops_str"
    done
} | awk -v nums_raw="$*" '
BEGIN {
    n = split(nums_raw, base_nums, " ")
    k = n - 1
    
    # Инициализируем базовую перестановку порядка операций: 1, 2, ..., k
    for (i = 1; i <= k; i++) perm[i] = i
    
    # Генерируем все k! перестановок (алгоритм Нарайаны / лексикографический перебор)
    p_count = 0
    while (1) {
        p_count++
        p_str = ""
        for (i = 1; i <= k; i++) p_str = p_str (i > 1 ? "," : "") perm[i]
        all_perms[p_count] = p_str
        
        i = k - 1
        while (i >= 1 && perm[i] >= perm[i + 1]) i--
        if (i < 1) break
        
        j = k
        while (perm[j] <= perm[i]) j--
        tmp = perm[i]; perm[i] = perm[j]; perm[j] = tmp
        
        l = i + 1; r = k
        while (l < r) {
            tmp = perm[l]; perm[l] = perm[r]; perm[r] = tmp
            l++; r--
        }
    }
}

{
    ops_line = $0
    for (i = 1; i <= k; i++) base_ops[i] = substr(ops_line, i, 1)
    
    # Для текущей комбинации знаков прогоняем все варианты порядка действий
    for (p = 1; p <= p_count; p++) {
        split(all_perms[p], order, ",")
        
        # Копируем рабочие массивы чисел, знаков и строковых выражений
        for (i = 1; i <= n; i++) {
            val[i] = base_nums[i] + 0
            expr[i] = base_nums[i]
        }
        for (i = 1; i <= k; i++) {
            op[i] = base_ops[i]
            # Отслеживаем текущие индексы позиций операций при сжатии списка
            idx_map[i] = i
        }
        
        div_zero = 0
        for (step = 1; step <= k; step++) {
            orig_pos = order[step]
            pos = idx_map[orig_pos]
            
            a = val[pos]
            b = val[pos + 1]
            cur_op = op[pos]
            
            if (cur_op == "+") res = a + b
            else if (cur_op == "-") res = a - b
            else if (cur_op == "*") res = a * b
            else if (cur_op == "/") {
                if (b == 0) { div_zero = 1; break }
                res = a / b
            }
            
            # Оборачиваем выполненное действие в скобки (кроме последнего шага)
            if (step < k) {
                new_expr = "(" expr[pos] " " cur_op " " expr[pos + 1] ")"
            } else {
                new_expr = expr[pos] " " cur_op " " expr[pos + 1]
            }
            
            val[pos] = res
            expr[pos] = new_expr
            
            # Сдвигаем оставшиеся элементы влево после слияния пары чисел
            rem = n - step
            for (m = pos + 1; m <= rem; m++) {
                val[m] = val[m + 1]
                expr[m] = expr[m + 1]
            }
            for (m = pos; m <= rem - 1; m++) {
                op[m] = op[m + 1]
            }
            for (m = 1; m <= k; m++) {
                if (idx_map[m] > pos) idx_map[m]--
            }
        }
        
        # Формируем строку порядка (например, 1243)
        ord_label = ""
        for (i = 1; i <= k; i++) ord_label = ord_label order[i]
        
        if (div_zero) {
            printf "[Порядок: %s] %s = ОШИБКА (деление на 0)\n", ord_label, expr[1]
        } else {
            printf "[Порядок: %s] %s = %.6g\n", ord_label, expr[1], val[1]
        }
    }
}
' | tee "$OUTPUT_FILE"

echo "----------------------------------------"
echo "Готово! Результаты сохранены в: $OUTPUT_FILE"
