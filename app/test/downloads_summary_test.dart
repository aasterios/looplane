import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/l10n/l10n.dart';
import 'package:looplane/net/downloads.dart';

DownloadTask task(DownloadPhase phase) =>
    DownloadTask(key: '${phase.name}${DateTime.now().microsecondsSinceEpoch}', title: 't')..phase = phase;

void main() {
  test('downloads bar summary', () {
    expect(downloadsSummary([]), '');
    expect(downloadsSummary([task(DownloadPhase.converting)]), 'Downloading 1 song');
    expect(
      downloadsSummary([
        task(DownloadPhase.queued),
        task(DownloadPhase.queued),
        task(DownloadPhase.downloading),
        task(DownloadPhase.converting),
        task(DownloadPhase.toDevice),
      ]),
      'Downloading 5 songs (2 queued)',
    );
    expect(
      downloadsSummary([task(DownloadPhase.queued), task(DownloadPhase.starting)]),
      'Downloading 2 songs',
      reason: 'all waiting: no "(2 queued)" repeat',
    );
    expect(
      downloadsSummary([task(DownloadPhase.downloading), task(DownloadPhase.failed), task(DownloadPhase.done)]),
      'Downloading 1 song · 1 failed',
    );
    expect(downloadsSummary([task(DownloadPhase.failed), task(DownloadPhase.failed)]), '2 failed');
  });

  test('downloads bar summary in Polish', () {
    appLanguage.value = AppLanguage.pl;
    addTearDown(() => appLanguage.value = AppLanguage.en);
    expect(downloadsSummary([]), '');
    expect(downloadsSummary([task(DownloadPhase.converting)]), 'Pobieram 1 utwór');
    expect(
      downloadsSummary([
        task(DownloadPhase.queued),
        task(DownloadPhase.queued),
        task(DownloadPhase.downloading),
        task(DownloadPhase.converting),
        task(DownloadPhase.toDevice),
      ]),
      'Pobieram 5 utworów (2 w kolejce)',
    );
    expect(
      downloadsSummary([task(DownloadPhase.queued), task(DownloadPhase.starting)]),
      'Pobieram 2 utwory',
      reason: 'all waiting: no "(2 w kolejce)" repeat',
    );
    expect(
      downloadsSummary([task(DownloadPhase.downloading), task(DownloadPhase.failed), task(DownloadPhase.done)]),
      'Pobieram 1 utwór · 1 nie udało się',
    );
    expect(downloadsSummary([task(DownloadPhase.failed), task(DownloadPhase.failed)]), '2 nie udały się');
  });
}
