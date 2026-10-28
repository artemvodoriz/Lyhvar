import os
import re
import yaml
import json
import openpyxl
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
from openpyxl.utils import get_column_letter

# Load accounts from accounts.json
with open('budget_data/accounts.json', 'r', encoding='utf-8') as f:
    accounts_cfg = json.load(f)

# Defined account order (matching user's traditional layout)
EUR_ACCOUNTS = ['DB Euro', 'Гаманець', 'DB Business', 'PayPal', 'Vanda DB', 'Скарбничка EUR']
USD_ACCOUNTS = ['Bar USD', 'BTB USD']
ALL_COL_ACCOUNTS = EUR_ACCOUNTS + USD_ACCOUNTS

MONTHS_RANGE = [
    ('2026-01', 'Січень 2026', 'Q1'),
    ('2026-02', 'Лютий 2026', 'Q1'),
    ('2026-03', 'Березень 2026', 'Q1'),
    ('2026-04', 'Квітень 2026', 'Q2'),
    ('2026-05', 'Травень 2026', 'Q2'),
    ('2026-06', 'Червень 2026', 'Q2'),
    ('2026-07', 'Липень 2026', 'Q3'),
    ('2026-08', 'Серпень 2026', 'Q3'),
    ('2026-09', 'Вересень 2026', 'Q3'),
]

def parse_markdown_month(m_id):
    path = f'budget_data/{m_id}.md'
    if not os.path.exists(path):
        return None
    with open(path, 'r', encoding='utf-8') as f:
        content = f.read()
    
    lines = content.split('\n')
    yaml_lines = []
    i = 1
    while i < len(lines) and lines[i].strip() != '---':
        yaml_lines.append(lines[i])
        i += 1
    meta = yaml.safe_load('\n'.join(yaml_lines))
    
    transfers = []
    transactions = []
    section = ''
    for line in lines[i+1:]:
        l_str = line.strip()
        if l_str.startswith('## Трансфери'):
            section = 'transfers'
        elif l_str.startswith('## Транзакції'):
            section = 'transactions'
        elif l_str.startswith('## '):
            section = 'other'
        elif l_str.startswith('|') and not l_str.startswith('| Дата') and not l_str.startswith('| :---'):
            parts = [p.strip() for p in l_str.split('|')[1:-1]]
            if section == 'transfers' and len(parts) >= 5:
                transfers.append({
                    'date': parts[0],
                    'desc': parts[1],
                    'from': parts[2],
                    'to': parts[3],
                    'amount': float(parts[4]),
                    'curr': parts[5] if len(parts) > 5 else 'EUR'
                })
            elif section == 'transactions' and len(parts) >= 6:
                transactions.append({
                    'date': parts[0],
                    'cat': parts[1],
                    'subcat': parts[2] if len(parts) > 6 else '',
                    'note': parts[3] if len(parts) > 6 else '',
                    'account': parts[4] if len(parts) > 6 else parts[2],
                    'amount': float(parts[5] if len(parts) > 6 else parts[3]),
                    'curr': parts[6] if len(parts) > 6 else (parts[4] if len(parts) > 4 else 'EUR')
                })
    return meta, transfers, transactions

# Styling definitions
font_title = Font(name='Arial', size=13, bold=True, color='FFFFFFFF')
font_section = Font(name='Arial', size=11, bold=True, color='FFFFFFFF')
font_header = Font(name='Arial', size=10, bold=True, color='FFFFFFFF')
font_subtotal = Font(name='Arial', size=10, bold=True, color='FF000000')
font_bold = Font(name='Arial', size=10, bold=True, color='FF000000')
font_regular = Font(name='Arial', size=10, color='FF000000')
font_small_gray = Font(name='Arial', size=9, italic=True, color='FF666666')

fill_navy_header = PatternFill(start_color='203764', end_color='203764', fill_type='solid') # Deep Navy
fill_green_header = PatternFill(start_color='10B981', end_color='10B981', fill_type='solid') # Pure Clean Emerald Green (matching app)
fill_red_header = PatternFill(start_color='EF4444', end_color='EF4444', fill_type='solid') # App Expense Red
fill_blue_header = PatternFill(start_color='3B82F6', end_color='3B82F6', fill_type='solid') # App Blue
fill_indigo_header = PatternFill(start_color='6366F1', end_color='6366F1', fill_type='solid') # Indigo
fill_kpi_bg = PatternFill(start_color='F2F4F8', end_color='F2F4F8', fill_type='solid')
fill_subtotal_bg = PatternFill(start_color='EAEFF7', end_color='EAEFF7', fill_type='solid')
fill_total_bg = PatternFill(start_color='D9E1F2', end_color='D9E1F2', fill_type='solid')
fill_initial_bg = PatternFill(start_color='FFF2CC', end_color='FFF2CC', fill_type='solid') # Light Yellow for Opening
fill_transfer_row = PatternFill(start_color='F0F7FF', end_color='F0F7FF', fill_type='solid') # Very soft delicate pastel sky blue
fill_income_row = PatternFill(start_color='F2FBF4', end_color='F2FBF4', fill_type='solid') # Very soft delicate pastel mint green
fill_zebra = PatternFill(start_color='F9FAFB', end_color='F9FAFB', fill_type='solid')

# Summary & Bottom Colors (aligned with app identity)
fill_income_total = PatternFill(start_color='D1FAE5', end_color='D1FAE5', fill_type='solid') # Soft pastel green, brighter than list rows
fill_expense_total = PatternFill(start_color='FEE2E2', end_color='FEE2E2', fill_type='solid') # Soft pastel red
fill_net_total = PatternFill(start_color='DBEAFE', end_color='DBEAFE', fill_type='solid') # Soft pastel blue
fill_balance_total = PatternFill(start_color='F1F5F9', end_color='F1F5F9', fill_type='solid') # Soft slate

font_income_total = Font(name='Arial', size=10, bold=True, color='FF065F46')
font_expense_total = Font(name='Arial', size=10, bold=True, color='FF991B1B')
font_net_total = Font(name='Arial', size=10, bold=True, color='FF1E40AF')
font_balance_total = Font(name='Arial', size=10, bold=True, color='FF0F172A')

thin_border_side = Side(border_style='thin', color='D9D9D9')
double_border_side = Side(border_style='double', color='000000')
border_all_thin = Border(left=thin_border_side, right=thin_border_side, top=thin_border_side, bottom=thin_border_side)
border_subtotal = Border(top=thin_border_side, bottom=thin_border_side, left=thin_border_side, right=thin_border_side)
border_final_total = Border(top=thin_border_side, bottom=double_border_side, left=thin_border_side, right=thin_border_side)

FORMAT_EUR = '#,##0.00 "€";[Red]-#,##0.00 "€";"-"'
FORMAT_USD = '#,##0.00 "$";[Red]-#,##0.00 "$";"-"'
FORMAT_PERCENT = '0.0%'
FORMAT_INT = '#,##0'

wb = openpyxl.Workbook()
# Remove default sheet
wb.remove(wb.active)

# Collect parsed data for all months
months_data = []
for m_id, m_title, q_id in MONTHS_RANGE:
    meta, tr, tx = parse_markdown_month(m_id)
    months_data.append({
        'id': m_id,
        'title': m_title,
        'quarter': q_id,
        'meta': meta,
        'transfers': tr,
        'transactions': tx
    })

# ==============================================================================
# SHEET 1: Загальний аналіз (Summary Sheet)
# ==============================================================================
ws_summary = wb.create_sheet(title='Загальний аналіз 2026')
ws_summary.views.sheetView[0].showGridLines = True

# Title Banner
ws_summary.merge_cells('B2:H2')
cell_banner = ws_summary['B2']
cell_banner.value = 'ФІНАНСОВИЙ АНАЛІЗ ТА ЗВЕДЕНИЙ БЮДЖЕТ (СІЧЕНЬ — ВЕРЕСЕНЬ 2026)'
cell_banner.font = font_title
cell_banner.fill = fill_navy_header
cell_banner.alignment = Alignment(horizontal='center', vertical='center')
ws_summary.row_dimensions[2].height = 36

# KPI Summary Cards in Rows 4-6
kpi_configs = [
    ('B', 'C', 'Загальний дохід (EUR)', 'C', 22, 'Сумарні надходження', fill_green_header, fill_income_total, 'FF065F46'),
    ('D', 'E', 'Загальні витрати (EUR)', 'D', 22, 'Сумарні витрати', fill_red_header, fill_expense_total, 'FF991B1B'),
    ('F', 'G', 'Чистий результат (EUR)', 'E', 22, 'Сальдо (Чистий потік)', fill_blue_header, fill_net_total, 'FF1E40AF'),
    ('H', 'I', 'Рівень заощаджень', None, None, '% збережених коштів', fill_indigo_header, fill_kpi_bg, 'FF312E81')
]

for col1, col2, title, src_col, src_row, subtitle, hdr_fill, bg_fill, text_color in kpi_configs:
    ws_summary.merge_cells(f'{col1}4:{col2}4')
    c_t = ws_summary[f'{col1}4']
    c_t.value = title
    c_t.font = font_header
    c_t.fill = hdr_fill
    c_t.alignment = Alignment(horizontal='center', vertical='center')
    
    ws_summary.merge_cells(f'{col1}5:{col2}5')
    c_v = ws_summary[f'{col1}5']
    c_v.font = Font(name='Arial', size=13, bold=True, color=text_color)
    c_v.alignment = Alignment(horizontal='center', vertical='center')
    c_v.fill = bg_fill
    c_v.border = border_all_thin
    
    ws_summary.merge_cells(f'{col1}6:{col2}6')
    c_s = ws_summary[f'{col1}6']
    c_s.value = subtitle
    c_s.font = font_small_gray
    c_s.alignment = Alignment(horizontal='center', vertical='center')
    c_s.fill = bg_fill
    c_s.border = border_all_thin

ws_summary.row_dimensions[4].height = 20
ws_summary.row_dimensions[5].height = 26
ws_summary.row_dimensions[6].height = 16

# Table 1: Monthly Dynamic (Rows 8 to 22)
table1_headers = [
    ('B', 'Період / Місяць', 20),
    ('C', 'Доходи (€)', 16),
    ('D', 'Витрати (€)', 16),
    ('E', 'Чистий результат (€)', 20),
    ('F', 'Накопичувальний баланс (€)', 24),
    ('G', '% Витрат до доходу', 18)
]

for col_l, h_text, width in table1_headers:
    cell = ws_summary[f'{col_l}8']
    cell.value = h_text
    cell.font = font_header
    cell.fill = fill_navy_header
    cell.alignment = Alignment(horizontal='center', vertical='center', wrap_text=True)
    cell.border = border_all_thin
    ws_summary.column_dimensions[col_l].width = width

ws_summary.row_dimensions[8].height = 24

curr_row = 9
q_start_row = curr_row
quarter_rows = {}

# Map months to their rows
month_row_map = {}

for idx, m in enumerate(months_data):
    m_sheet = m['title']
    month_row_map[m['id']] = curr_row
    
    ws_summary[f'B{curr_row}'].value = m['title']
    ws_summary[f'B{curr_row}'].font = font_regular
    ws_summary[f'B{curr_row}'].alignment = Alignment(horizontal='left')
    
    # Formulas linked to monthly sheets
    ws_summary[f'C{curr_row}'].value = f"='{m_sheet}'!M{m['summary_income_row']}" if 'summary_income_row' in m else 0
    ws_summary[f'C{curr_row}'].number_format = FORMAT_EUR
    ws_summary[f'C{curr_row}'].font = font_regular
    
    ws_summary[f'D{curr_row}'].value = f"='{m_sheet}'!M{m['summary_expense_row']}" if 'summary_expense_row' in m else 0
    ws_summary[f'D{curr_row}'].number_format = FORMAT_EUR
    ws_summary[f'D{curr_row}'].font = font_regular
    
    ws_summary[f'E{curr_row}'].value = f"=C{curr_row}+D{curr_row}"
    ws_summary[f'E{curr_row}'].number_format = FORMAT_EUR
    ws_summary[f'E{curr_row}'].font = font_bold
    
    # Running cumulative balance
    if idx == 0:
        ws_summary[f'F{curr_row}'].value = f"='{m_sheet}'!M{m['summary_balance_row']}" if 'summary_balance_row' in m else 0
    else:
        ws_summary[f'F{curr_row}'].value = f"='{m_sheet}'!M{m['summary_balance_row']}" if 'summary_balance_row' in m else 0
    ws_summary[f'F{curr_row}'].number_format = FORMAT_EUR
    ws_summary[f'F{curr_row}'].font = font_regular
    
    ws_summary[f'G{curr_row}'].value = f"=IF(C{curr_row}>0, ABS(D{curr_row})/C{curr_row}, 0)"
    ws_summary[f'G{curr_row}'].number_format = FORMAT_PERCENT
    ws_summary[f'G{curr_row}'].font = font_regular
    
    for c_letter in ['B', 'C', 'D', 'E', 'F', 'G']:
        ws_summary[f'{c_letter}{curr_row}'].border = border_all_thin
    
    ws_summary.row_dimensions[curr_row].height = 20
    curr_row += 1
    
    # Check if end of quarter (months 3, 6, 9)
    if (idx + 1) % 3 == 0:
        q_num = (idx + 1) // 3
        q_label = f"Підсумок Q{q_num} ({'Січ - Бер' if q_num==1 else ('Кві - Чер' if q_num==2 else 'Лип - Вер')})"
        q_r1 = curr_row - 3
        q_r2 = curr_row - 1
        
        ws_summary[f'B{curr_row}'].value = q_label
        ws_summary[f'B{curr_row}'].font = font_subtotal
        ws_summary[f'B{curr_row}'].fill = fill_subtotal_bg
        
        ws_summary[f'C{curr_row}'].value = f"=SUM(C{q_r1}:C{q_r2})"
        ws_summary[f'C{curr_row}'].number_format = FORMAT_EUR
        ws_summary[f'C{curr_row}'].font = font_subtotal
        ws_summary[f'C{curr_row}'].fill = fill_subtotal_bg
        
        ws_summary[f'D{curr_row}'].value = f"=SUM(D{q_r1}:D{q_r2})"
        ws_summary[f'D{curr_row}'].number_format = FORMAT_EUR
        ws_summary[f'D{curr_row}'].font = font_subtotal
        ws_summary[f'D{curr_row}'].fill = fill_subtotal_bg
        
        ws_summary[f'E{curr_row}'].value = f"=SUM(E{q_r1}:E{q_r2})"
        ws_summary[f'E{curr_row}'].number_format = FORMAT_EUR
        ws_summary[f'E{curr_row}'].font = font_subtotal
        ws_summary[f'E{curr_row}'].fill = fill_subtotal_bg
        
        ws_summary[f'F{curr_row}'].value = f"=F{q_r2}"
        ws_summary[f'F{curr_row}'].number_format = FORMAT_EUR
        ws_summary[f'F{curr_row}'].font = font_subtotal
        ws_summary[f'F{curr_row}'].fill = fill_subtotal_bg
        
        ws_summary[f'G{curr_row}'].value = f"=IF(C{curr_row}>0, ABS(D{curr_row})/C{curr_row}, 0)"
        ws_summary[f'G{curr_row}'].number_format = FORMAT_PERCENT
        ws_summary[f'G{curr_row}'].font = font_subtotal
        ws_summary[f'G{curr_row}'].fill = fill_subtotal_bg
        
        for c_letter in ['B', 'C', 'D', 'E', 'F', 'G']:
            ws_summary[f'{c_letter}{curr_row}'].border = border_subtotal
            
        ws_summary.row_dimensions[curr_row].height = 21
        quarter_rows[q_num] = curr_row
        curr_row += 1

# Grand Total Row for Period
total_row = curr_row
ws_summary[f'B{total_row}'].value = 'РАЗОМ ЗА ПЕРІОД (СІЧЕНЬ — ВЕРЕСЕНЬ)'
ws_summary[f'B{total_row}'].font = Font(name='Arial', size=10, bold=True, color='000000')
ws_summary[f'B{total_row}'].fill = fill_total_bg

# Sum of the 3 quarters
q_rows_str = ','.join([f'C{r}' for r in quarter_rows.values()])
ws_summary[f'C{total_row}'].value = f"=SUM({q_rows_str})"
ws_summary[f'C{total_row}'].number_format = FORMAT_EUR
ws_summary[f'C{total_row}'].font = font_bold
ws_summary[f'C{total_row}'].fill = fill_total_bg

q_rows_d = ','.join([f'D{r}' for r in quarter_rows.values()])
ws_summary[f'D{total_row}'].value = f"=SUM({q_rows_d})"
ws_summary[f'D{total_row}'].number_format = FORMAT_EUR
ws_summary[f'D{total_row}'].font = font_bold
ws_summary[f'D{total_row}'].fill = fill_total_bg

q_rows_e = ','.join([f'E{r}' for r in quarter_rows.values()])
ws_summary[f'E{total_row}'].value = f"=SUM({q_rows_e})"
ws_summary[f'E{total_row}'].number_format = FORMAT_EUR
ws_summary[f'E{total_row}'].font = font_bold
ws_summary[f'E{total_row}'].fill = fill_total_bg

ws_summary[f'F{total_row}'].value = f"=F{curr_row-2}"
ws_summary[f'F{total_row}'].number_format = FORMAT_EUR
ws_summary[f'F{total_row}'].font = font_bold
ws_summary[f'F{total_row}'].fill = fill_total_bg

ws_summary[f'G{total_row}'].value = f"=IF(C{total_row}>0, ABS(D{total_row})/C{total_row}, 0)"
ws_summary[f'G{total_row}'].number_format = FORMAT_PERCENT
ws_summary[f'G{total_row}'].font = font_bold
ws_summary[f'G{total_row}'].fill = fill_total_bg

for c_letter in ['B', 'C', 'D', 'E', 'F', 'G']:
    ws_summary[f'{c_letter}{total_row}'].border = border_final_total

ws_summary.row_dimensions[total_row].height = 24

# Set KPI values now that total_row is known
ws_summary['B5'].value = f"=C{total_row}"
ws_summary['B5'].number_format = FORMAT_EUR
ws_summary['D5'].value = f"=D{total_row}"
ws_summary['D5'].number_format = FORMAT_EUR
ws_summary['F5'].value = f"=E{total_row}"
ws_summary['F5'].number_format = FORMAT_EUR
ws_summary['H5'].value = f"=IF(C{total_row}>0, E{total_row}/C{total_row}, 0)"
ws_summary['H5'].number_format = FORMAT_PERCENT


# Table 2: Dynamics of Account Balances across months (Rows 26+)
curr_row += 3
ws_summary.merge_cells(f'B{curr_row}:K{curr_row}')
t2_title = ws_summary[f'B{curr_row}']
t2_title.value = 'ДИНАМІКА ТА СТАН ЗАЛИШКІВ НА РАХУНКАХ ЗА ПЕРІОД'
t2_title.font = font_header
t2_title.fill = fill_navy_header
t2_title.alignment = Alignment(horizontal='center', vertical='center')
ws_summary.row_dimensions[curr_row].height = 24
curr_row += 1

# Table 2 Headers
t2_headers = [
    ('B', 'Місяць', 18),
    ('C', 'DB Euro (€)', 14),
    ('D', 'Гаманець (€)', 13),
    ('E', 'DB Business (€)', 15),
    ('F', 'PayPal (€)', 13),
    ('G', 'Vanda DB (€)', 14),
    ('H', 'Скарбничка (€)', 15),
    ('I', 'Всього EUR (€)', 16),
    ('J', 'Bar USD ($)', 14),
    ('K', 'BTB USD ($)', 14),
    ('L', 'Всього USD ($)', 15),
]

for col_l, h_text, width in t2_headers:
    cell = ws_summary[f'{col_l}{curr_row}']
    cell.value = h_text
    cell.font = font_header
    cell.fill = fill_blue_header
    cell.alignment = Alignment(horizontal='center', vertical='center', wrap_text=True)
    cell.border = border_all_thin
    ws_summary.column_dimensions[col_l].width = width

ws_summary.row_dimensions[curr_row].height = 22
curr_row += 1
t2_data_start = curr_row

for idx, m in enumerate(months_data):
    m_sheet = m['title']
    ws_summary[f'B{curr_row}'].value = m['title']
    ws_summary[f'B{curr_row}'].font = font_regular
    ws_summary[f'B{curr_row}'].border = border_all_thin
    
    # DB Euro -> Col D in monthly sheet
    ws_summary[f'C{curr_row}'].value = f"='{m_sheet}'!D{m['summary_balance_row']}" if 'summary_balance_row' in m else 0
    ws_summary[f'C{curr_row}'].number_format = FORMAT_EUR
    
    # Гаманець -> Col E
    ws_summary[f'D{curr_row}'].value = f"='{m_sheet}'!E{m['summary_balance_row']}" if 'summary_balance_row' in m else 0
    ws_summary[f'D{curr_row}'].number_format = FORMAT_EUR
    
    # DB Business -> Col F
    ws_summary[f'E{curr_row}'].value = f"='{m_sheet}'!F{m['summary_balance_row']}" if 'summary_balance_row' in m else 0
    ws_summary[f'E{curr_row}'].number_format = FORMAT_EUR
    
    # PayPal -> Col G
    ws_summary[f'F{curr_row}'].value = f"='{m_sheet}'!G{m['summary_balance_row']}" if 'summary_balance_row' in m else 0
    ws_summary[f'F{curr_row}'].number_format = FORMAT_EUR
    
    # Vanda DB -> Col H
    ws_summary[f'G{curr_row}'].value = f"='{m_sheet}'!H{m['summary_balance_row']}" if 'summary_balance_row' in m else 0
    ws_summary[f'G{curr_row}'].number_format = FORMAT_EUR
    
    # Скарбничка EUR -> Col I
    ws_summary[f'H{curr_row}'].value = f"='{m_sheet}'!I{m['summary_balance_row']}" if 'summary_balance_row' in m else 0
    ws_summary[f'H{curr_row}'].number_format = FORMAT_EUR
    
    # Всього EUR -> Col M
    ws_summary[f'I{curr_row}'].value = f"=SUM(C{curr_row}:H{curr_row})"
    ws_summary[f'I{curr_row}'].number_format = FORMAT_EUR
    ws_summary[f'I{curr_row}'].font = font_bold
    ws_summary[f'I{curr_row}'].fill = fill_kpi_bg
    
    # Bar USD -> Col J
    ws_summary[f'J{curr_row}'].value = f"='{m_sheet}'!J{m['summary_balance_row']}" if 'summary_balance_row' in m else 0
    ws_summary[f'J{curr_row}'].number_format = FORMAT_USD
    
    # BTB USD -> Col K
    ws_summary[f'K{curr_row}'].value = f"='{m_sheet}'!K{m['summary_balance_row']}" if 'summary_balance_row' in m else 0
    ws_summary[f'K{curr_row}'].number_format = FORMAT_USD
    
    # Всього USD
    ws_summary[f'L{curr_row}'].value = f"=SUM(J{curr_row}:K{curr_row})"
    ws_summary[f'L{curr_row}'].number_format = FORMAT_USD
    ws_summary[f'L{curr_row}'].font = font_bold
    ws_summary[f'L{curr_row}'].fill = fill_kpi_bg
    
    for c_letter in ['B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L']:
        ws_summary[f'{c_letter}{curr_row}'].border = border_all_thin
        if c_letter not in ['I', 'L']:
            ws_summary[f'{c_letter}{curr_row}'].font = font_regular
            
    ws_summary.row_dimensions[curr_row].height = 20
    curr_row += 1

t2_data_end = curr_row - 1

# Final balance row
final_bal_row = curr_row
ws_summary[f'B{final_bal_row}'].value = 'Кінцевий залишок (Вересень)'
ws_summary[f'B{final_bal_row}'].font = font_bold
ws_summary[f'B{final_bal_row}'].fill = fill_subtotal_bg
for col_l in ['C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L']:
    ws_summary[f'{col_l}{final_bal_row}'].value = f"={col_l}{t2_data_end}"
    ws_summary[f'{col_l}{final_bal_row}'].number_format = FORMAT_USD if col_l in ['J', 'K', 'L'] else FORMAT_EUR
    ws_summary[f'{col_l}{final_bal_row}'].font = font_bold
    ws_summary[f'{col_l}{final_bal_row}'].fill = fill_subtotal_bg
    ws_summary[f'{col_l}{final_bal_row}'].border = border_subtotal

ws_summary.row_dimensions[final_bal_row].height = 22
curr_row += 1

# Change row (Delta)
delta_row = curr_row
ws_summary[f'B{delta_row}'].value = 'Зміна за період (Δ)'
ws_summary[f'B{delta_row}'].font = font_bold
ws_summary[f'B{delta_row}'].fill = fill_total_bg
first_m_sheet = months_data[0]['title']

col_to_monthly_col = {
    'C': 'D', # DB Euro
    'D': 'E', # Гаманець
    'E': 'F', # DB Business
    'F': 'G', # PayPal
    'G': 'H', # Vanda DB
    'H': 'I', # Скарбничка EUR
    'J': 'J', # Bar USD
    'K': 'K', # BTB USD
}

for col_l in ['C', 'D', 'E', 'F', 'G', 'H', 'J', 'K']:
    m_col = col_to_monthly_col[col_l]
    ws_summary[f'{col_l}{delta_row}'].value = f"={col_l}{final_bal_row}-'{first_m_sheet}'!{m_col}2"
    ws_summary[f'{col_l}{delta_row}'].number_format = FORMAT_USD if col_l in ['J', 'K'] else FORMAT_EUR
    ws_summary[f'{col_l}{delta_row}'].font = font_bold
    ws_summary[f'{col_l}{delta_row}'].fill = fill_total_bg
    ws_summary[f'{col_l}{delta_row}'].border = border_final_total

ws_summary[f'I{delta_row}'].value = f"=SUM(C{delta_row}:H{delta_row})"
ws_summary[f'I{delta_row}'].number_format = FORMAT_EUR
ws_summary[f'I{delta_row}'].font = font_bold
ws_summary[f'I{delta_row}'].fill = fill_total_bg
ws_summary[f'I{delta_row}'].border = border_final_total

ws_summary[f'L{delta_row}'].value = f"=SUM(J{delta_row}:K{delta_row})"
ws_summary[f'L{delta_row}'].number_format = FORMAT_USD
ws_summary[f'L{delta_row}'].font = font_bold
ws_summary[f'L{delta_row}'].fill = fill_total_bg
ws_summary[f'L{delta_row}'].border = border_final_total

ws_summary[f'B{delta_row}'].border = border_final_total
ws_summary.row_dimensions[delta_row].height = 24


# ==============================================================================
# MONTHLY SHEETS (Січень 2026 ... Вересень 2026)
# ==============================================================================
for m_idx, m in enumerate(months_data):
    sheet_title = m['title']
    ws = wb.create_sheet(title=sheet_title)
    ws.views.sheetView[0].showGridLines = True
    
    # Row 1: Headers
    headers = [
        ('A', 'ДАТА', 13),
        ('B', 'НАЙМЕНУВАННЯ', 30),
        ('C', 'Примітка', 30),
        ('D', 'DB Euro', 14),
        ('E', 'Гаманець', 13),
        ('F', 'DB Business', 14),
        ('G', 'PayPal', 13),
        ('H', 'Vanda DB', 14),
        ('I', 'Скарбничка EUR', 15),
        ('J', 'Bar USD', 13),
        ('K', 'BTB USD', 13),
        ('L', '', 4),
        ('M', 'EURO', 15),
        ('N', '', 4),
        ('O', 'USD', 15),
    ]
    
    for col_l, text, w in headers:
        cell = ws[f'{col_l}1']
        cell.value = text
        cell.font = font_header
        cell.fill = fill_green_header if text else PatternFill(fill_type=None)
        cell.alignment = Alignment(horizontal='center', vertical='center', wrap_text=True)
        if text:
            cell.border = border_all_thin
        ws.column_dimensions[col_l].width = w
        
    ws.row_dimensions[1].height = 24
    
    # Row 2: Початкова позиція (Opening Balances)
    meta = m['meta']
    op_bals = meta.get('opening_balances', {}) if meta else {}
    
    ws['B2'].value = 'Початкова позиція'
    ws['B2'].font = font_bold
    ws['B2'].fill = fill_initial_bg
    
    # Fill opening balances for accounts
    acc_to_col = {
        'DB Euro': 'D',
        'Гаманець': 'E',
        'DB Business': 'F',
        'PayPal': 'G',
        'Vanda DB': 'H',
        'Скарбничка EUR': 'I',
        'Bar EUR': 'I',
        'Bar USD': 'J',
        'BTB USD': 'K',
    }
    
    for acc_name, val in op_bals.items():
        if acc_name in acc_to_col:
            col_l = acc_to_col[acc_name]
            cell = ws[f'{col_l}2']
            cell.value = float(val)
            cell.number_format = FORMAT_USD if col_l in ['J', 'K'] else FORMAT_EUR
            cell.font = font_bold
            cell.fill = fill_initial_bg
            
    # Set 0.0 for any uninitialized account in row 2
    for col_l in ['D', 'E', 'F', 'G', 'H', 'I', 'J', 'K']:
        cell = ws[f'{col_l}2']
        if cell.value is None:
            cell.value = 0.0
            cell.number_format = FORMAT_USD if col_l in ['J', 'K'] else FORMAT_EUR
            cell.font = font_bold
            cell.fill = fill_initial_bg
            
    # Total EUR and Total USD for initial position
    ws['M2'].value = '=SUM(D2:I2)'
    ws['M2'].number_format = FORMAT_EUR
    ws['M2'].font = font_bold
    ws['M2'].fill = fill_initial_bg
    
    ws['O2'].value = '=SUM(J2:K2)'
    ws['O2'].number_format = FORMAT_USD
    ws['O2'].font = font_bold
    ws['O2'].fill = fill_initial_bg
    
    for col_l, _, _ in headers:
        if col_l not in ['L', 'N']:
            ws[f'{col_l}2'].border = border_all_thin
    ws.row_dimensions[2].height = 20
    
    # Build list of operations sorted by date
    operations = []
    
    # 1. Transfers
    for tr in m['transfers']:
        operations.append({
            'date': tr['date'],
            'type': 'transfer',
            'category': 'Трансфер коштів',
            'note': f"{tr['from']} ➔ {tr['to']}" if 'трансфер' in tr['desc'].lower() else tr['desc'],
            'from': tr['from'],
            'to': tr['to'],
            'amount': tr['amount'],
            'curr': tr['curr']
        })
        
    # 2. Transactions
    for tx in m['transactions']:
        note_str = tx['note']
        if tx['subcat'] and tx['subcat'] != tx['cat']:
            note_str = f"{tx['subcat']} — {note_str}" if note_str else tx['subcat']
            
        operations.append({
            'date': tx['date'],
            'type': 'transaction',
            'category': tx['cat'],
            'note': note_str,
            'account': tx['account'],
            'amount': tx['amount'],
            'curr': tx['curr']
        })
        
    # Sort strictly chronologically by date/time
    operations.sort(key=lambda op: op['date'])
    
    row_idx = 3
    first_tx_row = row_idx
    last_date_str = None
    
    for op in operations:
        raw_date = op['date']
        day_str = raw_date.split(' ')[0] if ' ' in raw_date else raw_date
        
        # Decide row fill: pastel blue for transfers, pastel green for income
        if op['type'] == 'transfer':
            row_fill = fill_transfer_row
        elif op['type'] == 'transaction' and op['amount'] > 0:
            row_fill = fill_income_row
        else:
            row_fill = None
            
        # Date column: show on first transaction of day, leave empty on subsequent
        if day_str != last_date_str:
            parts = day_str.split('-')
            if len(parts) == 3:
                display_date = f"{parts[2]}.{parts[1]}.{parts[0]}"
            else:
                display_date = day_str
            ws[f'A{row_idx}'].value = display_date
            last_date_str = day_str
        else:
            ws[f'A{row_idx}'].value = None
            
        ws[f'A{row_idx}'].alignment = Alignment(horizontal='center', vertical='center')
        ws[f'A{row_idx}'].font = font_regular
        
        # Category
        ws[f'B{row_idx}'].value = op['category']
        ws[f'B{row_idx}'].alignment = Alignment(horizontal='left', vertical='center')
        ws[f'B{row_idx}'].font = font_regular
        
        # Note
        ws[f'C{row_idx}'].value = op['note']
        ws[f'C{row_idx}'].alignment = Alignment(horizontal='left', vertical='center')
        ws[f'C{row_idx}'].font = font_regular
        
        # Account placement
        if op['type'] == 'transaction':
            acc_name = op['account']
            if acc_name in acc_to_col:
                col_l = acc_to_col[acc_name]
                ws[f'{col_l}{row_idx}'].value = op['amount']
                ws[f'{col_l}{row_idx}'].number_format = FORMAT_USD if op['curr'] == 'USD' else FORMAT_EUR
                ws[f'{col_l}{row_idx}'].font = font_regular
                ws[f'{col_l}{row_idx}'].alignment = Alignment(horizontal='right', vertical='center')
        elif op['type'] == 'transfer':
            from_acc = op['from']
            to_acc = op['to']
            amt = abs(op['amount'])
            
            if from_acc in acc_to_col:
                col_l = acc_to_col[from_acc]
                ws[f'{col_l}{row_idx}'].value = -amt
                ws[f'{col_l}{row_idx}'].number_format = FORMAT_USD if op['curr'] == 'USD' else FORMAT_EUR
                ws[f'{col_l}{row_idx}'].font = font_regular
                ws[f'{col_l}{row_idx}'].alignment = Alignment(horizontal='right', vertical='center')
                
            if to_acc in acc_to_col:
                col_l = acc_to_col[to_acc]
                ws[f'{col_l}{row_idx}'].value = amt
                ws[f'{col_l}{row_idx}'].number_format = FORMAT_USD if op['curr'] == 'USD' else FORMAT_EUR
                ws[f'{col_l}{row_idx}'].font = font_regular
                ws[f'{col_l}{row_idx}'].alignment = Alignment(horizontal='right', vertical='center')
                
        # Row total for EURO (sum of D..I)
        ws[f'M{row_idx}'].value = f"=SUM(D{row_idx}:I{row_idx})"
        ws[f'M{row_idx}'].number_format = FORMAT_EUR
        ws[f'M{row_idx}'].font = font_regular
        ws[f'M{row_idx}'].alignment = Alignment(horizontal='right', vertical='center')
        
        # Row total for USD (sum of J..K)
        ws[f'O{row_idx}'].value = f"=SUM(J{row_idx}:K{row_idx})"
        ws[f'O{row_idx}'].number_format = FORMAT_USD
        ws[f'O{row_idx}'].font = font_regular
        ws[f'O{row_idx}'].alignment = Alignment(horizontal='right', vertical='center')
        
        for col_l, _, _ in headers:
            if col_l not in ['L', 'N']:
                cell = ws[f'{col_l}{row_idx}']
                cell.border = border_all_thin
                if row_fill is not None:
                    cell.fill = row_fill
                    
        ws.row_dimensions[row_idx].height = 20
        row_idx += 1
        
    last_tx_row = row_idx - 1
    
    # Separator empty row
    row_idx += 1
    
    # Summary Rows:
    # Sub-header row for Accounts Breakdown
    acc_hdr_row = row_idx
    ws[f'B{acc_hdr_row}'].value = 'ПІДСУМОК ПО РАХУНКАХ'
    ws[f'B{acc_hdr_row}'].font = font_bold
    ws[f'B{acc_hdr_row}'].alignment = Alignment(horizontal='left', vertical='center')
    ws[f'B{acc_hdr_row}'].border = border_subtotal
    
    ws[f'C{acc_hdr_row}'].value = 'Всього EUR (€)'
    ws[f'C{acc_hdr_row}'].font = font_bold
    ws[f'C{acc_hdr_row}'].alignment = Alignment(horizontal='right', vertical='center')
    ws[f'C{acc_hdr_row}'].border = border_subtotal
    
    for col_l, acc_title, _ in headers:
        if col_l in ['D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'M', 'O']:
            cell = ws[f'{col_l}{acc_hdr_row}']
            cell.value = acc_title
            cell.font = font_bold
            cell.alignment = Alignment(horizontal='right', vertical='center')
            cell.border = border_subtotal
            
    ws.row_dimensions[acc_hdr_row].height = 20
    row_idx += 1

    # 1. ПРИБУТКИ (Income)
    income_row = row_idx
    m['summary_income_row'] = income_row
    ws[f'B{income_row}'].value = 'ПРИБУТКИ'
    ws[f'B{income_row}'].font = font_income_total
    ws[f'B{income_row}'].fill = fill_income_total
    ws[f'B{income_row}'].border = border_subtotal
    
    # Total EUR immediately in Column C!
    ws[f'C{income_row}'].value = f'=SUM(D{income_row}:I{income_row})'
    ws[f'C{income_row}'].number_format = FORMAT_EUR
    ws[f'C{income_row}'].font = font_income_total
    ws[f'C{income_row}'].fill = fill_income_total
    ws[f'C{income_row}'].alignment = Alignment(horizontal='right', vertical='center')
    ws[f'C{income_row}'].border = border_subtotal
    
    for col_l in ['D', 'E', 'F', 'G', 'H', 'I', 'J', 'K']:
        cell = ws[f'{col_l}{income_row}']
        cell.value = f'=SUMIFS({col_l}{first_tx_row}:{col_l}{last_tx_row}, {col_l}{first_tx_row}:{col_l}{last_tx_row}, ">0", B{first_tx_row}:B{last_tx_row}, "<>Трансфер коштів")'
        cell.number_format = FORMAT_USD if col_l in ['J', 'K'] else FORMAT_EUR
        cell.font = font_income_total
        cell.fill = fill_income_total
        cell.border = border_subtotal
        cell.alignment = Alignment(horizontal='right', vertical='center')
        
    ws[f'M{income_row}'].value = f'=SUM(D{income_row}:I{income_row})'
    ws[f'M{income_row}'].number_format = FORMAT_EUR
    ws[f'M{income_row}'].font = font_income_total
    ws[f'M{income_row}'].fill = fill_income_total
    ws[f'M{income_row}'].border = border_subtotal
    ws[f'M{income_row}'].alignment = Alignment(horizontal='right', vertical='center')
    
    ws[f'O{income_row}'].value = f'=SUM(J{income_row}:K{income_row})'
    ws[f'O{income_row}'].number_format = FORMAT_USD
    ws[f'O{income_row}'].font = font_income_total
    ws[f'O{income_row}'].fill = fill_income_total
    ws[f'O{income_row}'].border = border_subtotal
    ws[f'O{income_row}'].alignment = Alignment(horizontal='right', vertical='center')
    
    ws.row_dimensions[income_row].height = 22
    row_idx += 1
    
    # 2. ВИТРАТИ (Expenses)
    expense_row = row_idx
    m['summary_expense_row'] = expense_row
    ws[f'B{expense_row}'].value = 'ВИТРАТИ'
    ws[f'B{expense_row}'].font = font_expense_total
    ws[f'B{expense_row}'].fill = fill_expense_total
    ws[f'B{expense_row}'].border = border_subtotal
    
    # Total EUR immediately in Column C!
    ws[f'C{expense_row}'].value = f'=SUM(D{expense_row}:I{expense_row})'
    ws[f'C{expense_row}'].number_format = FORMAT_EUR
    ws[f'C{expense_row}'].font = font_expense_total
    ws[f'C{expense_row}'].fill = fill_expense_total
    ws[f'C{expense_row}'].alignment = Alignment(horizontal='right', vertical='center')
    ws[f'C{expense_row}'].border = border_subtotal

    for col_l in ['D', 'E', 'F', 'G', 'H', 'I', 'J', 'K']:
        cell = ws[f'{col_l}{expense_row}']
        cell.value = f'=SUMIFS({col_l}{first_tx_row}:{col_l}{last_tx_row}, {col_l}{first_tx_row}:{col_l}{last_tx_row}, "<0", B{first_tx_row}:B{last_tx_row}, "<>Трансфер коштів")'
        cell.number_format = FORMAT_USD if col_l in ['J', 'K'] else FORMAT_EUR
        cell.font = font_expense_total
        cell.fill = fill_expense_total
        cell.border = border_subtotal
        cell.alignment = Alignment(horizontal='right', vertical='center')
        
    ws[f'M{expense_row}'].value = f'=SUM(D{expense_row}:I{expense_row})'
    ws[f'M{expense_row}'].number_format = FORMAT_EUR
    ws[f'M{expense_row}'].font = font_expense_total
    ws[f'M{expense_row}'].fill = fill_expense_total
    ws[f'M{expense_row}'].border = border_subtotal
    ws[f'M{expense_row}'].alignment = Alignment(horizontal='right', vertical='center')
    
    ws[f'O{expense_row}'].value = f'=SUM(J{expense_row}:K{expense_row})'
    ws[f'O{expense_row}'].number_format = FORMAT_USD
    ws[f'O{expense_row}'].font = font_expense_total
    ws[f'O{expense_row}'].fill = fill_expense_total
    ws[f'O{expense_row}'].border = border_subtotal
    ws[f'O{expense_row}'].alignment = Alignment(horizontal='right', vertical='center')
    
    ws.row_dimensions[expense_row].height = 22
    row_idx += 1
    
    # 3. ПІДСУМОК (Net Result)
    net_row = row_idx
    ws[f'B{net_row}'].value = 'ПІДСУМОК (Сальдо)'
    ws[f'B{net_row}'].font = font_net_total
    ws[f'B{net_row}'].fill = fill_net_total
    ws[f'B{net_row}'].border = border_subtotal
    
    # Net EUR immediately in Column C!
    ws[f'C{net_row}'].value = f'=C{income_row}+C{expense_row}'
    ws[f'C{net_row}'].number_format = FORMAT_EUR
    ws[f'C{net_row}'].font = font_net_total
    ws[f'C{net_row}'].fill = fill_net_total
    ws[f'C{net_row}'].alignment = Alignment(horizontal='right', vertical='center')
    ws[f'C{net_row}'].border = border_subtotal

    for col_l in ['D', 'E', 'F', 'G', 'H', 'I', 'J', 'K']:
        cell = ws[f'{col_l}{net_row}']
        cell.value = f'=SUM({col_l}{income_row}:{col_l}{expense_row})'
        cell.number_format = FORMAT_USD if col_l in ['J', 'K'] else FORMAT_EUR
        cell.font = font_net_total
        cell.fill = fill_net_total
        cell.border = border_subtotal
        cell.alignment = Alignment(horizontal='right', vertical='center')
        
    ws[f'M{net_row}'].value = f'=M{income_row}+M{expense_row}'
    ws[f'M{net_row}'].number_format = FORMAT_EUR
    ws[f'M{net_row}'].font = font_net_total
    ws[f'M{net_row}'].fill = fill_net_total
    ws[f'M{net_row}'].border = border_subtotal
    ws[f'M{net_row}'].alignment = Alignment(horizontal='right', vertical='center')
    
    ws[f'O{net_row}'].value = f'=O{income_row}+O{expense_row}'
    ws[f'O{net_row}'].number_format = FORMAT_USD
    ws[f'O{net_row}'].font = font_net_total
    ws[f'O{net_row}'].fill = fill_net_total
    ws[f'O{net_row}'].border = border_subtotal
    ws[f'O{net_row}'].alignment = Alignment(horizontal='right', vertical='center')
    
    ws.row_dimensions[net_row].height = 22
    row_idx += 2
    
    # 4. Залишок (Closing Balance)
    balance_row = row_idx
    m['summary_balance_row'] = balance_row
    ws[f'B{balance_row}'].value = 'Залишок на кінець місяця'
    ws[f'B{balance_row}'].font = font_balance_total
    ws[f'B{balance_row}'].fill = fill_balance_total
    ws[f'B{balance_row}'].border = border_final_total
    
    # Closing EUR immediately in Column C!
    ws[f'C{balance_row}'].value = f'=SUM(D{balance_row}:I{balance_row})'
    ws[f'C{balance_row}'].number_format = FORMAT_EUR
    ws[f'C{balance_row}'].font = font_balance_total
    ws[f'C{balance_row}'].fill = fill_balance_total
    ws[f'C{balance_row}'].alignment = Alignment(horizontal='right', vertical='center')
    ws[f'C{balance_row}'].border = border_final_total

    for col_l in ['D', 'E', 'F', 'G', 'H', 'I', 'J', 'K']:
        cell = ws[f'{col_l}{balance_row}']
        cell.value = f'=SUM({col_l}2:{col_l}{last_tx_row})'
        cell.number_format = FORMAT_USD if col_l in ['J', 'K'] else FORMAT_EUR
        cell.font = font_balance_total
        cell.fill = fill_balance_total
        cell.border = border_final_total
        cell.alignment = Alignment(horizontal='right', vertical='center')
        
    ws[f'M{balance_row}'].value = f'=SUM(D{balance_row}:I{balance_row})'
    ws[f'M{balance_row}'].number_format = FORMAT_EUR
    ws[f'M{balance_row}'].font = font_balance_total
    ws[f'M{balance_row}'].fill = fill_balance_total
    ws[f'M{balance_row}'].border = border_final_total
    ws[f'M{balance_row}'].alignment = Alignment(horizontal='right', vertical='center')
    
    ws[f'O{balance_row}'].value = f'=SUM(J{balance_row}:K{balance_row})'
    ws[f'O{balance_row}'].number_format = FORMAT_USD
    ws[f'O{balance_row}'].font = font_balance_total
    ws[f'O{balance_row}'].fill = fill_balance_total
    ws[f'O{balance_row}'].border = border_final_total
    ws[f'O{balance_row}'].alignment = Alignment(horizontal='right', vertical='center')
    
    ws.row_dimensions[balance_row].height = 24
    
    # Dedicated Summary Card Block: ФІНАНСОВІ ПІДСУМКИ МІСЯЦЯ
    row_idx += 2
    card_start = row_idx
    
    ws.merge_cells(f'B{card_start}:F{card_start}')
    card_title = ws[f'B{card_start}']
    card_title.value = f'ФІНАНСОВІ ПІДСУМКИ МІСЯЦЯ ({sheet_title.upper()})'
    card_title.font = Font(name='Arial', size=11, bold=True, color='FFFFFFFF')
    card_title.fill = fill_green_header
    card_title.alignment = Alignment(horizontal='center', vertical='center')
    for col_l in ['B', 'C', 'D', 'E', 'F']:
        ws[f'{col_l}{card_start}'].border = border_all_thin
    ws.row_dimensions[card_start].height = 26
    row_idx += 1
    
    # Sub-headers for the card
    ws[f'B{row_idx}'].value = 'ФІНАНСОВИЙ ПОКАЗНИК'
    ws[f'B{row_idx}'].font = font_header
    ws[f'B{row_idx}'].fill = fill_navy_header
    ws[f'B{row_idx}'].alignment = Alignment(horizontal='left', vertical='center')
    ws[f'B{row_idx}'].border = border_all_thin
    
    ws[f'C{row_idx}'].value = 'СУМА В ЄВРО (€)'
    ws[f'C{row_idx}'].font = font_header
    ws[f'C{row_idx}'].fill = fill_navy_header
    ws[f'C{row_idx}'].alignment = Alignment(horizontal='right', vertical='center')
    ws[f'C{row_idx}'].border = border_all_thin
    
    ws[f'D{row_idx}'].value = 'СУМА В ДОЛАРАХ ($)'
    ws[f'D{row_idx}'].font = font_header
    ws[f'D{row_idx}'].fill = fill_navy_header
    ws[f'D{row_idx}'].alignment = Alignment(horizontal='right', vertical='center')
    ws[f'D{row_idx}'].border = border_all_thin
    
    ws.merge_cells(f'E{row_idx}:F{row_idx}')
    c_note_hdr = ws[f'E{row_idx}']
    c_note_hdr.value = 'ОПИС / ПРИМІТКА ДЛЯ ДОДАТКУ'
    c_note_hdr.font = font_header
    c_note_hdr.fill = fill_navy_header
    c_note_hdr.alignment = Alignment(horizontal='center', vertical='center')
    ws[f'E{row_idx}'].border = border_all_thin
    ws[f'F{row_idx}'].border = border_all_thin
    ws.row_dimensions[row_idx].height = 22
    row_idx += 1
    
    card_items = [
        (
            'Загальний дохід (Прибутки)',
            f'=C{income_row}',
            f'=O{income_row}',
            'Сума всіх надходжень по всіх рахунках за місяць',
            fill_income_total,
            font_income_total,
            border_subtotal
        ),
        (
            'Загальні витрати',
            f'=C{expense_row}',
            f'=O{expense_row}',
            'Сума всіх списань та оплат по всіх рахунках',
            fill_expense_total,
            font_expense_total,
            border_subtotal
        ),
        (
            'Чистий загальний прибуток (Сальдо)',
            f'=C{net_row}',
            f'=O{net_row}',
            'Чистий фінансовий результат (як на головному екрані додатку)',
            fill_net_total,
            font_net_total,
            border_subtotal
        ),
        (
            'Загальний капітал (Залишок коштів)',
            f'=C{balance_row}',
            f'=O{balance_row}',
            'Фактичний залишок коштів на кінець звітного місяця',
            fill_balance_total,
            font_balance_total,
            border_final_total
        ),
    ]
    
    for label, eur_f, usd_f, desc, f_fill, f_font, f_border in card_items:
        ws[f'B{row_idx}'].value = label
        ws[f'B{row_idx}'].font = f_font
        ws[f'B{row_idx}'].fill = f_fill
        ws[f'B{row_idx}'].border = f_border
        ws[f'B{row_idx}'].alignment = Alignment(horizontal='left', vertical='center')
        
        ws[f'C{row_idx}'].value = eur_f
        ws[f'C{row_idx}'].number_format = FORMAT_EUR
        ws[f'C{row_idx}'].font = f_font
        ws[f'C{row_idx}'].fill = f_fill
        ws[f'C{row_idx}'].border = f_border
        ws[f'C{row_idx}'].alignment = Alignment(horizontal='right', vertical='center')
        
        ws[f'D{row_idx}'].value = usd_f
        ws[f'D{row_idx}'].number_format = FORMAT_USD
        ws[f'D{row_idx}'].font = f_font
        ws[f'D{row_idx}'].fill = f_fill
        ws[f'D{row_idx}'].border = f_border
        ws[f'D{row_idx}'].alignment = Alignment(horizontal='right', vertical='center')
        
        ws.merge_cells(f'E{row_idx}:F{row_idx}')
        c_desc = ws[f'E{row_idx}']
        c_desc.value = desc
        c_desc.font = Font(name='Arial', size=9, italic=True, color='FF333333')
        c_desc.fill = f_fill
        c_desc.border = f_border
        c_desc.alignment = Alignment(horizontal='left', vertical='center')
        ws[f'F{row_idx}'].border = f_border
        ws[f'F{row_idx}'].fill = f_fill
        
        ws.row_dimensions[row_idx].height = 24
        row_idx += 1
    
    # Freeze only top rows 1 & 2 (NO vertical column freeze to avoid shadow line)
    ws.freeze_panes = 'A3'

# Now re-link Summary sheet with actual row numbers calculated
for idx, m in enumerate(months_data):
    m_sheet = m['title']
    r = month_row_map[m['id']]
    ws_summary[f'C{r}'].value = f"='{m_sheet}'!M{m['summary_income_row']}"
    ws_summary[f'D{r}'].value = f"='{m_sheet}'!M{m['summary_expense_row']}"
    ws_summary[f'F{r}'].value = f"='{m_sheet}'!M{m['summary_balance_row']}"

# And update Table 2 dynamic cells in Summary
for idx, m in enumerate(months_data):
    m_sheet = m['title']
    r = t2_data_start + idx
    ws_summary[f'C{r}'].value = f"='{m_sheet}'!D{m['summary_balance_row']}"
    ws_summary[f'D{r}'].value = f"='{m_sheet}'!E{m['summary_balance_row']}"
    ws_summary[f'E{r}'].value = f"='{m_sheet}'!F{m['summary_balance_row']}"
    ws_summary[f'F{r}'].value = f"='{m_sheet}'!G{m['summary_balance_row']}"
    ws_summary[f'G{r}'].value = f"='{m_sheet}'!H{m['summary_balance_row']}"
    ws_summary[f'H{r}'].value = f"='{m_sheet}'!I{m['summary_balance_row']}"
    ws_summary[f'J{r}'].value = f"='{m_sheet}'!J{m['summary_balance_row']}"
    ws_summary[f'K{r}'].value = f"='{m_sheet}'!K{m['summary_balance_row']}"

# Save workbook
output_path = 'Експорт_Бюджет_2026_01-2026_09.xlsx'
wb.save(output_path)
print(f'Initial openpyxl workbook saved to {output_path}')

# Post-processing: Calculate and inject cached <v> values so QuickLook and mobile viewers display values immediately
import zipfile
import xml.etree.ElementTree as ET
import shutil
import formulas

def inject_cached_values(xlsx_path):
    print('Calculating workbook model with formulas package...')
    xl_model = formulas.ExcelModel().loads(xlsx_path).finish()
    res = xl_model.calculate()
    
    with zipfile.ZipFile(xlsx_path, 'r') as zin:
        wb_xml = ET.fromstring(zin.read('xl/workbook.xml'))
        ns = {'s': 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
        sheets_el = wb_xml.find('s:sheets', ns)
        sheet_files = {}
        for idx, s in enumerate(sheets_el):
            sheet_files[f'xl/worksheets/sheet{idx+1}.xml'] = s.get('name').upper()
            
    temp_zip = xlsx_path + '.tmp'
    with zipfile.ZipFile(xlsx_path, 'r') as zin, zipfile.ZipFile(temp_zip, 'w', compression=zipfile.ZIP_DEFLATED) as zout:
        for item in zin.infolist():
            content = zin.read(item.filename)
            if item.filename in sheet_files:
                s_name = sheet_files[item.filename]
                ET.register_namespace('', 'http://schemas.openxmlformats.org/spreadsheetml/2006/main')
                root = ET.fromstring(content)
                for c in root.iter('{http://schemas.openxmlformats.org/spreadsheetml/2006/main}c'):
                    f = c.find('{http://schemas.openxmlformats.org/spreadsheetml/2006/main}f')
                    if f is not None:
                        coord = c.get('r')
                        k = f"'[{xlsx_path}]{s_name}'!{coord}"
                        if k in res:
                            v_obj = res[k]
                            raw_val = v_obj.value[0,0] if hasattr(v_obj, 'value') else v_obj
                            if raw_val is not None and not (isinstance(raw_val, str) and raw_val == 'empty'):
                                v_el = c.find('{http://schemas.openxmlformats.org/spreadsheetml/2006/main}v')
                                if v_el is None:
                                    v_el = ET.SubElement(c, '{http://schemas.openxmlformats.org/spreadsheetml/2006/main}v')
                                v_el.text = str(raw_val)
                content = ET.tostring(root, encoding='utf-8', xml_declaration=True)
            zout.writestr(item, content)
            
    shutil.move(temp_zip, xlsx_path)
    print(f'Successfully injected cached formula values into {xlsx_path}!')

inject_cached_values(output_path)
print(f'All processing complete for {output_path} with {len(wb.sheetnames)} sheets.')
