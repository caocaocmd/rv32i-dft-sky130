#!/usr/bin/env python3
"""Build documentation data and SVG charts from the checked-in coverage reports."""
import csv
import re
from html import escape
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DOCS = ROOT / 'docs'
ASSETS = DOCS / 'assets'
ASSETS.mkdir(exist_ok=True)
rows = []
for folder, model in [('sa', 'SA'), ('comb', 'SA'), ('tr', 'LOC'), ('los', 'LOS')]:
    for path in sorted((ROOT / 'atpg/reports' / folder).glob('*.rpt')):
        fields = dict(re.findall(r'^([\w_%]+):\s*([^\r\n]+)', path.read_text(), re.M))
        block = path.name.rsplit('_', 2)[0]
        row = dict(model=model, block=block, source=path.relative_to(ROOT).as_posix())
        for key in ['total_raw_faults', 'structural_eligible', 'denominator', 'detected', 'redundant', 'undetected', 'vector_count', 'atpg_rounds']:
            row[key] = int(fields[key])
        for key in ['fault_coverage_%', 'test_coverage_%']:
            row[key] = float(fields[key])
        assert row['detected'] + row['undetected'] == row['denominator'], path
        assert row['denominator'] + row['redundant'] == row['structural_eligible'], path
        assert abs(100 * row['detected'] / row['structural_eligible'] - row['fault_coverage_%']) <= .00051, path
        assert abs(100 * row['detected'] / row['denominator'] - row['test_coverage_%']) <= .00051, path
        rows.append(row)

with (DOCS / 'coverage_data.csv').open('w', newline='', encoding='utf-8') as stream:
    writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
    writer.writeheader()
    writer.writerows(rows)

totals = {}
for model in ['SA', 'LOC', 'LOS']:
    subset = [r for r in rows if r['model'] == model]
    t = {key: sum(r[key] for r in subset) for key in ['total_raw_faults', 'structural_eligible', 'denominator', 'detected', 'redundant', 'undetected', 'vector_count']}
    t.update(blocks=len(subset), fc=100*t['detected']/t['structural_eligible'], tc=100*t['detected']/t['denominator'])
    totals[model] = t

def svg_start(width, height, title, desc):
    return [f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}" role="img" aria-labelledby="title desc">', f'<title id="title">{escape(title)}</title><desc id="desc">{escape(desc)}</desc>', '<rect width="100%" height="100%" rx="16" fill="#f8fafc"/>', '<g font-family="Arial, sans-serif" fill="#0f172a">']

def text(x, y, value, size=14, color='#0f172a', weight='normal'):
    return f'<text x="{x}" y="{y}" font-size="{size}" fill="{color}" font-weight="{weight}">{escape(str(value))}</text>'

svg = svg_start(960, 385, 'Hierarchical ATPG coverage', 'Weighted FC and TC from checked-in reports. SA uses 14 blocks; LOC and LOS use 11 blocks.')
svg += [text(30, 38, 'Hierarchical ATPG coverage', 24, weight='bold'), text(30, 64, 'Weighted by fault counts | SA: 14 blocks; LOC / LOS: 11 blocks', 14, '#475569')]
for i, (model, t) in enumerate(totals.items()):
    y = 107 + i*80
    svg.append(text(30, y+22, model, 18, weight='bold'))
    for j, (key, color, label) in enumerate([('fc', '#2563eb', 'FC'), ('tc', '#0d9488', 'TC')]):
        yy = y + j*26
        svg += [f'<rect x="130" y="{yy}" width="650" height="18" rx="4" fill="#e2e8f0"/>', f'<rect x="130" y="{yy}" width="{6.5*t[key]:.3f}" height="18" rx="4" fill="{color}"/>', text(795, yy+14, f'{label} {t[key]:.3f}%', 14, color)]
svg += [text(130, 356, 'FC = detected / structural eligible; TC excludes proven redundant faults.', 13, '#475569'), '</g></svg>']
(ASSETS / 'coverage-summary.svg').write_text('\n'.join(svg), encoding='utf-8')

loc = {r['block']: r for r in rows if r['model'] == 'LOC'}
los = {r['block']: r for r in rows if r['model'] == 'LOS'}
ordered = sorted(loc, key=lambda b: los[b]['fault_coverage_%']-loc[b]['fault_coverage_%'], reverse=True)
svg = svg_start(1080, 780, 'Transition fault coverage by block', 'LOC and LOS fault coverage comparison for all 11 scan blocks, sorted by FC improvement.')
svg += [text(30, 38, 'Transition FC: LOC vs LOS', 24, weight='bold'), text(30, 65, 'Same 11 blocks | bars: FC (%) | right: gain in percentage points', 14, '#475569'), text(300, 92, 'LOC', 14, '#64748b'), text(370, 92, 'LOS', 14, '#2563eb')]
for i, block in enumerate(ordered):
    y = 115 + i*55
    svg.append(text(30, y+20, block, 14))
    for j, (r, color) in enumerate([(loc[block], '#64748b'), (los[block], '#2563eb')]):
        value = r['fault_coverage_%']
        svg += [f'<rect x="240" y="{y+j*20}" width="580" height="14" rx="3" fill="#e2e8f0"/>', f'<rect x="240" y="{y+j*20}" width="{5.8*value:.3f}" height="14" rx="3" fill="{color}"/>', text(835, y+j*20+12, f'{value:.3f}%', 12, color)]
    gain = 100*(los[block]['detected']/los[block]['structural_eligible']-loc[block]['detected']/loc[block]['structural_eligible'])
    svg.append(text(940, y+22, f'+{gain:.3f} pp', 15, '#0d9488', 'bold'))
svg += [text(30, 755, 'Source: atpg/reports/tr/*_coverage.rpt and atpg/reports/los/*_coverage.rpt', 13, '#475569'), '</g></svg>']
(ASSETS / 'transition-by-block.svg').write_text('\n'.join(svg), encoding='utf-8')

lines = ['# 测试数据与统计口径', '', '本页由仓库内的 36 份覆盖率报告生成，反映已有实验记录；本次文档整理没有重新执行 ATPG 或门级仿真。', '', '![故障覆盖率与测试覆盖率](assets/coverage-summary.svg)', '', '## 汇总结果', '', '| 模型 | 模块数 | 原始故障 | 结构合格故障 | TC 分母 | 检出 | 冗余 | 未检出 | 压缩向量 | FC | TC |', '|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|']
for model, t in totals.items():
    lines.append(f"| {model} | {t['blocks']} | {t['total_raw_faults']:,} | {t['structural_eligible']:,} | {t['denominator']:,} | {t['detected']:,} | {t['redundant']:,} | {t['undetected']:,} | {t['vector_count']:,} | {t['fc']:.3f}% | {t['tc']:.3f}% |")
delta = totals['LOS']['fc']-totals['LOC']['fc']
lines += ['', '## 如何理解这些数字', '', '- **Raw**：报告中的原始故障数量，尚未应用全部排除及折叠规则。', '- **FC（fault coverage）** = `detected / structural_eligible × 100%`。', '- **TC（test coverage）** = `detected / denominator × 100%`，其中 `denominator = structural_eligible − redundant`。', '- 汇总 FC、TC 由故障计数求和后计算，不能直接平均模块百分比；SA 启用故障折叠，transition 禁用故障折叠。', '- 100% TC 只表示当前模型及排除策略下的可测试故障已检出；不代表全芯片 100% FC 或完成流片签核。', '- 向量数来自报告中的 `vector_count`，为压缩后数量；下载包保存的导出向量为压缩前 `raw_vectors`。', '', '## LOC 与 LOS 对比', '', 'LOC（Launch-on-Capture）通过功能捕获时钟发射跃迁；LOS（Launch-on-Shift）通过最后一次扫描移位发射跃迁，再捕获响应。两者的可激活故障集合和已证明冗余故障数可能不同。', '', f'在同一组 11 个模块中，LOS 的汇总 FC 比 LOC 高 **{delta:.3f} 个百分点**；压缩向量由 **{totals["LOC"]["vector_count"]:,}** 增至 **{totals["LOS"]["vector_count"]:,}**。该差值使用原始计数计算后取三位小数。', '', '![各模块 LOC/LOS 故障覆盖率](assets/transition-by-block.svg)', '', '提升最大的模块是 `fail_table`，其后为 `bisr_word_router`。这是当前块级模型的实验结果，不能直接推广为任意设计的收益。LOS 还需要满足 `scan_en` 的高速时序约束，当前报告没有提供这项 STA 签核证据。', '', '## SA 剩余故障', '', 'SA 共剩余 15 个 `never_attempted` 故障：`rv32i_csr` 13 个、`rv32i_trap_ctrl` 2 个。两份报告均记录 `atpg_terminal: MAX_ROUNDS`、`atpg_rounds: 20`、`atpg_timeout: 0`。这些故障没有被证明不可测试；继续实验应记录新的参数及报告。', '', '## 逐模块数据与来源', '', '| 模型 | 模块 / 原始报告 | 检出 / TC 分母 | 冗余 | 未检出 | FC | TC | 压缩向量 |', '|---|---|---:|---:|---:|---:|---:|---:|']
for r in rows:
    lines.append(f"| {r['model']} | [{r['block']}](../{r['source']}) | {r['detected']} / {r['denominator']} | {r['redundant']} | {r['undetected']} | {r['fault_coverage_%']:.3f}% | {r['test_coverage_%']:.3f}% | {r['vector_count']} |")
lines += ['', '## 更新与复核', '', '在仓库根目录执行（仅需 Python 标准库）：', '', '```sh', 'python scripts/docs/generate_results.py', '```', '', '脚本检查每份报告的计数关系及 FC，重新生成本页、[CSV 数据](coverage_data.csv)和两张 SVG 图。原始实验报告不作修改。范围和验证限制见 [limitations.md](limitations.md)。', '']
(DOCS / 'results.md').write_text('\n'.join(lines), encoding='utf-8')
print(f'Generated results from {len(rows)} reports; LOC-to-LOS gain: {delta:.6f} pp')
for model, t in totals.items():
    print(f"{model}: FC={t['fc']:.6f}%, TC={t['tc']:.6f}%, vectors={t['vector_count']}")
