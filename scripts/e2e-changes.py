#!/usr/bin/env python3
import json
import os
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / 'build/Remark.app/Contents/MacOS/Remark'
WORK = Path(tempfile.mkdtemp(prefix='remark-e2e-'))

BASE = '''# 문서

첫 문단은 사과와 배를 설명합니다.

둘째 문단은 **굵은글씨**가 들어 있는 문장입니다.

셋째 문단입니다 여기도 내용이 있습니다.

- 항목 하나
- 항목 둘
- 항목 셋

| 이름 | 값 |
|---|---|
| a | 1 |
| b | 2 |

마지막 문단.
'''

BOLD_BASE = '# 문서\n\n이 문장은 굵은**글씨** 입니다.\n'
ALERT_BASE = '# 문서\n\n> [!NOTE]\n> 사과 내용입니다.\n'
LIST_BASE = '# 문서\n\n- 항목 하나\n- 항목 둘\n- 항목 셋\n\n끝.\n'
PARA_BASE = '# 문서\n\n첫 문단.\n\n둘째 문단.\n\n셋째 문단.\n'


def save(path, text):
    tmp = str(path) + '.tmp'
    with open(tmp, 'w') as file:
        file.write(text)
    os.replace(tmp, path)


def read_log(log):
    try:
        return log.read_text()
    except FileNotFoundError:
        return ''


def change_tuples(log):
    found = re.findall(r'changes added=(\d+) modified=(\d+) removed=(\d+) places=(\d+)', read_log(log))
    return [tuple(map(int, item)) for item in found]


def has_js_error(log):
    return 'update-js-error' in read_log(log)


def wait_for(predicate, timeout=5):
    deadline = time.time() + timeout
    while time.time() < deadline:
        if predicate():
            return True
        time.sleep(0.05)
    return False


def terminate(proc, stdout):
    proc.terminate()
    try:
        proc.wait(timeout=3)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait()
    stdout.close()


def run_case(name, steps, expected, base=BASE, sequence=None, debug=False, autoconfirm=False, check=None):
    path = WORK / f'{name}.md'
    log = WORK / f'{name}.log'
    path.write_text(base)
    stdout = open(log, 'w')
    env = dict(os.environ)
    if debug or autoconfirm:
        env['REMARK_DIFF_DEBUG'] = '1'
    if autoconfirm:
        env['REMARK_DIFF_AUTOCONFIRM'] = '1'
    proc = subprocess.Popen([str(APP), str(path)], stdout=stdout, stderr=subprocess.STDOUT, env=env)
    ready = wait_for(lambda: 'first-paint' in read_log(log) or proc.poll() is not None)
    updates_ok = ready
    for index, text in enumerate(steps, 1):
        save(path, text)
        updates_ok = wait_for(lambda count=index: len(change_tuples(log)) >= count or has_js_error(log)) and updates_ok
        if autoconfirm:
            updates_ok = wait_for(
                lambda count=index: read_log(log).count('confirm remaining=0 bar=0') >= count
            ) and updates_ok
    time.sleep(0.15)
    terminate(proc, stdout)

    tuples = change_tuples(log)
    got = tuples[-1] if tuples else None
    ok = updates_ok and got == expected and not has_js_error(log)
    if sequence is not None:
        ok = ok and tuples == sequence
    detail = ''
    if check is not None:
        check_ok, detail = check(log)
        ok = ok and check_ok
    print(f'{"PASS" if ok else "FAIL"} {name}: expected={expected} got={got}{detail}')
    return ok


def highlight_check(expected_texts):
    def check(log):
        found = re.findall(r'highlight-ranges unit=\S+ texts=(\[.*\])', read_log(log))
        if not found:
            return False, ' highlight-log=missing'
        try:
            texts = json.loads(found[-1])
        except json.JSONDecodeError:
            return False, ' highlight-log=invalid'
        return texts == expected_texts, f' highlight={texts}'

    return check


def deletion_check(pattern):
    def check(log):
        found = re.findall(r'deletion-marker ([^\n]+)', read_log(log))
        if not found:
            return False, ' deletion-log=missing'
        ok = all(re.search(part, found[-1]) for part in pattern)
        return ok, f' deletion={found[-1]}'

    return check


def confirm_check(log):
    ok = 'confirm remaining=0 bar=0' in read_log(log)
    return ok, f' confirm-zero={ok}'


def continuous_steps():
    step1 = BASE.replace('사과와', '포도와')
    step2 = step1.replace('셋째 문단입니다', '셋째 문단이 수정되어')
    step3 = step2.replace('- 항목 둘\n', '- 항목 둘\n- 새 항목\n')
    step4 = step3.replace('| b | 2 |', '| b | 3 |')
    step5 = step4.replace('마지막 문단.', '마지막 문장은 완전히 다릅니다.')
    return [step1, step2, step3, step4, step5]


def main():
    build = subprocess.run([str(ROOT / 'scripts/make-app.sh')], cwd=ROOT, capture_output=True, text=True)
    if build.returncode != 0:
        print(build.stdout)
        print(build.stderr)
        return 1
    if not APP.exists():
        print(f'실행 파일이 없습니다: {APP}')
        return 1

    s = BASE
    results = [
        run_case('one-word', [s.replace('사과와', '포도와')], (0, 1, 0, 1)),
        run_case('insert-top', [s.replace('# 문서\n', '새 맨 앞 문단.\n\n# 문서\n')], (1, 0, 0, 1)),
        run_case('delete-para', [s.replace('셋째 문단입니다 여기도 내용이 있습니다.\n\n', '')], (0, 0, 1, 1)),
        run_case(
            'move-para',
            [s.replace('첫 문단은 사과와 배를 설명합니다.\n\n', '').replace(
                '마지막 문단.\n', '마지막 문단.\n\n첫 문단은 사과와 배를 설명합니다.\n'
            )],
            (1, 0, 1, 2),
        ),
        run_case('list-add', [s.replace('- 항목 둘\n', '- 항목 둘\n- 새 항목\n')], (1, 0, 0, 1)),
        run_case('table-cell', [s.replace('| b | 2 |', '| b | 3 |')], (0, 1, 0, 1)),
        run_case(
            'cumulative',
            [s.replace('사과와', '포도와'), s.replace('사과와', '포도와').replace('마지막 문단.', '마지막 문단 수정됨 여기.')],
            (1, 1, 1, 2),
        ),
        run_case('revert', [s.replace('사과와', '포도와'), s], (0, 0, 0, 0)),
        run_case('empty-new', [''], (0, 0, 11, 1)),
        run_case('empty-base', [s], (11, 0, 0, 1), base=''),
        run_case(
            'continuous-5',
            continuous_steps(),
            (2, 3, 1, 4),
            sequence=[
                (0, 1, 0, 1),
                (0, 2, 0, 2),
                (1, 2, 0, 3),
                (1, 3, 0, 4),
                (2, 3, 1, 4),
            ],
        ),
        run_case(
            'confirm-zero',
            [
                s.replace('사과와', '포도와'),
                s.replace('사과와', '포도와').replace('마지막 문단.', '마지막 문단. 보충'),
            ],
            (0, 1, 0, 1),
            sequence=[(0, 1, 0, 1), (0, 1, 0, 1)],
            autoconfirm=True,
            check=confirm_check,
        ),
        run_case(
            'bold-range',
            [BOLD_BASE.replace('굵은**글씨**', '굵은**문장**')],
            (0, 1, 0, 1),
            base=BOLD_BASE,
            debug=True,
            check=highlight_check(['굵은문장']),
        ),
        run_case(
            'alert-range',
            [ALERT_BASE.replace('사과', '포도')],
            (0, 1, 0, 1),
            base=ALERT_BASE,
            debug=True,
            check=highlight_check(['포도']),
        ),
        run_case(
            'list-delete-middle',
            [LIST_BASE.replace('- 항목 둘\n', '')],
            (0, 0, 1, 1),
            base=LIST_BASE,
            debug=True,
            check=deletion_check([r'type=li/ul', r'after-item=1']),
        ),
        run_case(
            'paragraph-delete-middle',
            [PARA_BASE.replace('둘째 문단.\n\n', '')],
            (0, 0, 1, 1),
            base=PARA_BASE,
            debug=True,
            check=deletion_check([r'type=p', r'after-block=2']),
        ),
    ]
    print(f'{sum(results)}/{len(results)} passed')
    print(f'work={WORK}')
    return 0 if all(results) else 1


if __name__ == '__main__':
    sys.exit(main())
