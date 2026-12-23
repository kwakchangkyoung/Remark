#!/usr/bin/env python3
import os
import plistlib
import re
import shutil
import socket
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TEST_ROOT = Path('/tmp/remark-update-test')
TARGET_APP = TEST_ROOT / 'Remark.app'
BUNDLE_ID = 'app.remark.Remark'
DOCUMENT = ROOT / 'samples/gfm.md'
LOW_VERSION = '0.0.1'
HIGH_VERSION = '0.0.2'
LOW_BUILD = 901
HIGH_BUILD = 902
ZIP_NAME = f'Remark-{HIGH_VERSION}.zip'


def run(command, cwd=None, env=None, stdout=None):
    return subprocess.run(command, cwd=cwd, env=env, stdout=stdout, stderr=subprocess.STDOUT, check=True)


def wait_for(predicate, timeout=10, interval=0.05):
    deadline = time.time() + timeout
    while time.time() < deadline:
        if predicate():
            return True
        time.sleep(interval)
    return False


def read_text(path):
    try:
        return path.read_text(errors='replace')
    except FileNotFoundError:
        return ''


def bundle_build(app):
    result = subprocess.run(
        ['plutil', '-extract', 'CFBundleVersion', 'raw', str(app / 'Contents/Info.plist')],
        capture_output=True,
        text=True,
    )
    return result.stdout.strip() if result.returncode == 0 else 'missing'


def copy_app(source, destination):
    if destination.exists():
        shutil.rmtree(destination)
    subprocess.run(['ditto', str(source), str(destination)], check=True)


def choose_port():
    with socket.socket() as sock:
        sock.bind(('127.0.0.1', 0))
        return sock.getsockname()[1]


def build_test_app(version, build_number, feed_url, log_path):
    env = os.environ.copy()
    env['REMARK_BUILD_NUMBER'] = str(build_number)
    env['REMARK_SPARKLE_FEED_URL'] = feed_url
    with log_path.open('w') as output:
        run([str(ROOT / 'scripts/make-app.sh'), version], cwd=ROOT, env=env, stdout=output)


def terminate_process(process):
    if process.poll() is None:
        process.terminate()
    try:
        process.wait(timeout=4)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait()


def wait_for_http(server_log, name, count, timeout=15):
    return wait_for(lambda: read_text(server_log).count(f'GET /{name} ') >= count, timeout=timeout)


def capture_sparkle_log(path):
    try:
        result = subprocess.run(
            [
                'log',
                'show',
                '--last',
                '4m',
                '--style',
                'compact',
                '--predicate',
                'subsystem == "org.sparkle-project.Sparkle"',
            ],
            capture_output=True,
            text=True,
            timeout=25,
        )
        path.write_text(result.stdout + result.stderr, errors='replace')
    except (subprocess.SubprocessError, OSError) as error:
        path.write_text(f'log show 실패: {error}\n')


def launch_update_attempt(label, zip_count, timeout=15):
    log_path = TEST_ROOT / f'{label}.log'
    env = os.environ.copy()
    env['REMARK_UPDATE_CHECK_ON_LAUNCH'] = '1'
    output = log_path.open('w')
    process = subprocess.Popen(
        [str(TARGET_APP / 'Contents/MacOS/Remark'), str(DOCUMENT)],
        stdout=output,
        stderr=subprocess.STDOUT,
        env=env,
    )
    try:
        first_paint = wait_for(lambda: 'first-paint' in read_text(log_path), timeout=10)
        downloaded = wait_for_http(TEST_ROOT / 'http-server.log', ZIP_NAME, zip_count, timeout=timeout)
        time.sleep(3)
    finally:
        terminate_process(process)
        output.close()
    return first_paint, downloaded, log_path


def launch_without_document(label, previous_feed_count, timeout=10):
    log_path = TEST_ROOT / f'{label}.log'
    env = os.environ.copy()
    env['REMARK_UPDATE_CHECK_ON_LAUNCH'] = '1'
    output = log_path.open('w')
    process = subprocess.Popen(
        [str(TARGET_APP / 'Contents/MacOS/Remark')],
        stdout=output,
        stderr=subprocess.STDOUT,
        env=env,
    )
    try:
        server_log = TEST_ROOT / 'http-server.log'
        feed_requested = wait_for(
            lambda: read_text(server_log).count('GET /appcast.xml ') > previous_feed_count,
            timeout=timeout,
        )
        time.sleep(0.5)
    finally:
        terminate_process(process)
        output.close()
    return feed_requested, log_path


def relaunch_and_check(log_path):
    output = log_path.open('w')
    process = subprocess.Popen(
        [str(TARGET_APP / 'Contents/MacOS/Remark'), str(DOCUMENT)],
        stdout=output,
        stderr=subprocess.STDOUT,
    )
    try:
        ready = wait_for(lambda: 'first-paint' in read_text(log_path), timeout=10)
    finally:
        terminate_process(process)
        output.close()
    return ready


def export_defaults(backup):
    result = subprocess.run(
        ['defaults', 'export', BUNDLE_ID, str(backup)],
        capture_output=True,
    )
    return result.returncode == 0 and backup.exists()


def exported_keys(path):
    try:
        with path.open('rb') as file:
            return set(plistlib.load(file).keys())
    except (OSError, plistlib.InvalidFileException):
        return set()


def restore_defaults(backup, should_import, domain_existed):
    original_keys = exported_keys(backup) if should_import else set()
    if should_import and backup.exists():
        subprocess.run(['defaults', 'import', BUNDLE_ID, str(backup)], capture_output=True)
    elif not domain_existed:
        subprocess.run(['defaults', 'delete', BUNDLE_ID], capture_output=True)
        return

    test_keys = {'SUAutomaticallyUpdate', 'SUHasLaunchedBefore', 'SULastCheckTime', 'SUUpdateGroupIdentifier'}
    for key in test_keys - original_keys:
        subprocess.run(['defaults', 'delete', BUNDLE_ID, key], capture_output=True)


def server_accepts_feed(port):
    try:
        return urllib.request.urlopen(f'http://127.0.0.1:{port}/appcast.xml', timeout=0.3).status == 200
    except OSError:
        return False


def main():
    if TARGET_APP.exists() or TEST_ROOT.exists():
        shutil.rmtree(TEST_ROOT)
    TEST_ROOT.mkdir(parents=True)
    serve_dir = TEST_ROOT / 'serve'
    artifact_dir = TEST_ROOT / 'artifacts'
    serve_dir.mkdir()
    artifact_dir.mkdir()

    evidence = ROOT / 'build/update-e2e'
    if evidence.exists():
        shutil.rmtree(evidence)
    evidence.mkdir(parents=True)

    port = choose_port()
    feed_url = f'http://127.0.0.1:{port}/appcast.xml'
    download_prefix = f'http://127.0.0.1:{port}/'
    defaults_backup = TEST_ROOT / 'defaults-before.plist'
    defaults_existed = subprocess.run(['defaults', 'read', BUNDLE_ID], capture_output=True).returncode == 0
    defaults_exported = export_defaults(defaults_backup)
    server = None
    server_output = None
    success = False
    forged_rejected = False
    relaunch_ready = False
    no_doc_started = False

    try:
        build_test_app(LOW_VERSION, LOW_BUILD, feed_url, TEST_ROOT / 'build-a.log')
        copy_app(ROOT / 'build/Remark.app', artifact_dir / 'Remark-A.app')
        copy_app(artifact_dir / 'Remark-A.app', TARGET_APP)

        build_test_app(HIGH_VERSION, HIGH_BUILD, feed_url, TEST_ROOT / 'build-b.log')
        zip_path = serve_dir / ZIP_NAME
        subprocess.run(
            ['ditto', '-c', '-k', '--keepParent', 'Remark.app', str(zip_path)],
            cwd=ROOT / 'build',
            check=True,
        )
        generate_appcast = ROOT / '.build/artifacts/sparkle/Sparkle/bin/generate_appcast'
        with (TEST_ROOT / 'generate-appcast.log').open('w') as output:
            run(
                [
                    str(generate_appcast),
                    '--account',
                    'app.remark.Remark',
                    '--download-url-prefix',
                    download_prefix,
                    '--embed-release-notes',
                    '-o',
                    str(serve_dir / 'appcast.xml'),
                    str(serve_dir),
                ],
                stdout=output,
            )

        server_log = TEST_ROOT / 'http-server.log'
        server_output = server_log.open('w')
        server = subprocess.Popen(
            [sys.executable, '-m', 'http.server', str(port), '--bind', '127.0.0.1'],
            cwd=serve_dir,
            stdout=subprocess.DEVNULL,
            stderr=server_output,
        )
        server_ready = wait_for(lambda: server_accepts_feed(port), timeout=5)
        if not server_ready:
            raise RuntimeError('로컬 HTTP 서버가 준비되지 않았습니다')

        subprocess.run(['defaults', 'write', BUNDLE_ID, 'SUAutomaticallyUpdate', '-bool', 'YES'], check=True)

        first_paint, downloaded, _valid_log = launch_update_attempt('valid-update', zip_count=1)
        updated = wait_for(lambda: bundle_build(TARGET_APP) == str(HIGH_BUILD), timeout=10)
        updated_build = bundle_build(TARGET_APP)
        success = first_paint and downloaded and updated

        relaunch_ready = success and relaunch_and_check(TEST_ROOT / 'valid-relaunch.log')

        feed_count_before_no_doc = read_text(server_log).count('GET /appcast.xml ')
        no_doc_started, _no_doc_log = launch_without_document('no-document-update', feed_count_before_no_doc)

        original_appcast = (serve_dir / 'appcast.xml').read_text()
        (serve_dir / 'appcast.valid.xml').write_text(original_appcast)
        match = re.search(r'sparkle:edSignature="([^"]+)"', original_appcast)
        if not match:
            raise RuntimeError('appcast에서 EdDSA 서명을 찾지 못했습니다')
        signature = match.group(1)
        forged_signature = ('A' if not signature.startswith('A') else 'B') + signature[1:]
        (serve_dir / 'appcast.xml').write_text(original_appcast.replace(signature, forged_signature))

        copy_app(artifact_dir / 'Remark-A.app', TARGET_APP)
        forge_first_paint, forge_downloaded, _forge_log = launch_update_attempt('forged-update', zip_count=2)
        time.sleep(2)
        forged_build = bundle_build(TARGET_APP)
        forged_rejected = forge_first_paint and forge_downloaded and forged_build == str(LOW_BUILD)

        capture_sparkle_log(TEST_ROOT / 'sparkle-unified.log')

        print(f'{"PASS" if success else "FAIL"} valid-update: build {LOW_BUILD} -> {updated_build}')
        print(f'{"PASS" if relaunch_ready else "FAIL"} valid-update-relaunch: first-paint={relaunch_ready}')
        print(f'{"PASS" if no_doc_started else "FAIL"} no-document-updater-start: feed-requested={no_doc_started}')
        print(f'{"PASS" if forged_rejected else "FAIL"} forged-update-rejected: build={forged_build}')
    finally:
        if server is not None:
            terminate_process(server)
        if server_output is not None:
            server_output.close()
        restore_defaults(defaults_backup, defaults_exported, defaults_existed)
        for name in [
            'build-a.log',
            'build-b.log',
            'generate-appcast.log',
            'valid-update.log',
            'valid-relaunch.log',
            'no-document-update.log',
            'forged-update.log',
            'http-server.log',
            'sparkle-unified.log',
        ]:
            path = TEST_ROOT / name
            if path.exists():
                shutil.copy2(path, evidence / name)
        for name in ['appcast.xml', 'appcast.valid.xml']:
            path = serve_dir / name
            if path.exists():
                shutil.copy2(path, evidence / name)
        if TEST_ROOT.exists():
            shutil.rmtree(TEST_ROOT)

    if not (success and relaunch_ready and no_doc_started and forged_rejected):
        print(f'evidence={evidence}')
        return 1

    sparkle_text = read_text(evidence / 'sparkle-unified.log')
    valid_signed = 'OK: EdDSA signature is correct for update' in sparkle_text
    forged_logged = 'EdDSA signature does not match' in sparkle_text
    print(f'sparkle-log-valid-signature={valid_signed}')
    print(f'sparkle-log-forged-rejection={forged_logged}')
    print(f'evidence={evidence}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
