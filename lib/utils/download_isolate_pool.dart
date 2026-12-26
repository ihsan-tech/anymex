import 'dart:collection';
import 'dart:isolate';
import 'dart:async';
import 'dart:io';
import 'package:anymex_extension_runtime_bridge/Models/Source.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:pointycastle/export.dart';

class _WorkerHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback = (cert, host, port) => true;
  }
}

// GRABBED EVERYTHING FROM MANGAYOMI AND MODIFIED FOR ANYMEX, CREDIT TO MANGAYOMI TEAM FOR THE BASE IMPLEMENTATION

class PageUrl {
  final String url;
  final Map<String, String>? headers;
  final String? fileName;

  PageUrl({required this.url, this.headers, this.fileName});
}

class TsInfo {
  final String url;
  final String name;
  final Uint8List? key;
  final Uint8List? iv;

  TsInfo({required this.url, required this.name, this.key, this.iv});
}

class DownloadProgress {
  final int completed;
  final int total;
  final ItemType itemType;
  final PageUrl? pageUrl;
  final TsInfo? segment;
  final bool isCompleted;
  final int? bytes;

  DownloadProgress(this.completed, this.total, this.itemType,
      {this.pageUrl, this.segment, this.isCompleted = false, this.bytes});
}

class DownloadComplete {}

final downloadTaskCancellation = <String, bool>{};

class DownloadIsolatePool {
  static DownloadIsolatePool? _instance;
  final List<_PoolWorker> _workers = [];
  final Queue<_DownloadTask> _taskQueue = Queue();
  final Set<int> _availableWorkers = {};
  final Map<String, ReceivePort> _activeTaskReceivePorts = {};
  final Map<String, void Function(Exception)> _activeTaskErrorCallbacks = {};
  final int poolSize;
  bool _initialized = false;

  DownloadIsolatePool._({this.poolSize = 3});

  static DownloadIsolatePool get instance {
    _instance ??= DownloadIsolatePool._();
    return _instance!;
  }

  static void configure({int poolSize = 3}) {
    if (_instance != null && _instance!._initialized) {
      return;
    }
    _instance = DownloadIsolatePool._(poolSize: poolSize);
  }

  Future<void> initialize() async {
    if (_initialized) return;

    for (int i = 0; i < poolSize; i++) {
      final worker = await _PoolWorker.create(i);
      _workers.add(worker);
      _availableWorkers.add(i);
    }

    _initialized = true;
  }

  Future<void> submitFileDownload({
    required String taskId,
    required List<PageUrl> pageUrls,
    required int concurrentDownloads,
    int chunks = 1,
    required ItemType itemType,
    required void Function(DownloadProgress) onProgress,
    required void Function() onComplete,
    required void Function(Exception) onError,
  }) async {
    if (!_initialized) await initialize();

    downloadTaskCancellation[taskId] = false;

    final receivePort = ReceivePort();
    _activeTaskReceivePorts[taskId] = receivePort;
    _activeTaskErrorCallbacks[taskId] = onError;

    final task = _DownloadTask(
      taskId: taskId,
      type: _TaskType.fileDownload,
      params: FileDownloadParams(
        taskId: taskId,
        pageUrls: pageUrls,
        concurrentDownloads: concurrentDownloads,
        chunks: chunks,
        itemType: itemType,
      ),
      sendPort: receivePort.sendPort,
    );

    receivePort.listen((message) {
      if (downloadTaskCancellation[taskId] == true) {
        _activeTaskReceivePorts.remove(taskId);
        _activeTaskErrorCallbacks.remove(taskId);
        receivePort.close();
        return;
      }

      if (message is DownloadProgress) {
        onProgress(message);
      } else if (message is DownloadComplete) {
        _activeTaskReceivePorts.remove(taskId);
        _activeTaskErrorCallbacks.remove(taskId);
        downloadTaskCancellation.remove(taskId);
        receivePort.close();
        onComplete();
      } else if (message is Exception) {
        _activeTaskReceivePorts.remove(taskId);
        _activeTaskErrorCallbacks.remove(taskId);
        downloadTaskCancellation.remove(taskId);
        receivePort.close();
        onError(message);
      }
    });

    _enqueueTask(task);
  }

  Future<void> submitM3u8Download({
    required String taskId,
    required List<TsInfo> segments,
    required String tempDir,
    required Uint8List? key,
    required Uint8List? iv,
    required int? mediaSequence,
    required int concurrentDownloads,
    required Map<String, String>? headers,
    required ItemType itemType,
    required void Function(DownloadProgress) onProgress,
    required void Function() onComplete,
    required void Function(Exception) onError,
  }) async {
    if (!_initialized) await initialize();

    downloadTaskCancellation[taskId] = false;

    final receivePort = ReceivePort();
    _activeTaskReceivePorts[taskId] = receivePort;
    _activeTaskErrorCallbacks[taskId] = onError;

    final task = _DownloadTask(
      taskId: taskId,
      type: _TaskType.m3u8Download,
      params: M3u8DownloadParams(
        taskId: taskId,
        segments: segments,
        tempDir: tempDir,
        key: key,
        iv: iv,
        mediaSequence: mediaSequence,
        concurrentDownloads: concurrentDownloads,
        headers: headers,
        itemType: itemType,
      ),
      sendPort: receivePort.sendPort,
    );

    receivePort.listen((message) {
      if (downloadTaskCancellation[taskId] == true) {
        _activeTaskReceivePorts.remove(taskId);
        _activeTaskErrorCallbacks.remove(taskId);
        receivePort.close();
        return;
      }

      if (message is DownloadProgress) {
        onProgress(message);
      } else if (message is DownloadComplete) {
        _activeTaskReceivePorts.remove(taskId);
        _activeTaskErrorCallbacks.remove(taskId);
        downloadTaskCancellation.remove(taskId);
        receivePort.close();
        onComplete();
      } else if (message is Exception) {
        _activeTaskReceivePorts.remove(taskId);
        _activeTaskErrorCallbacks.remove(taskId);
        downloadTaskCancellation.remove(taskId);
        receivePort.close();
        onError(message);
      }
    });

    _enqueueTask(task);
  }

  void cancelTask(String taskId) {
    downloadTaskCancellation[taskId] = true;
    _taskQueue.removeWhere((t) => t.taskId == taskId);

    final errorCallback = _activeTaskErrorCallbacks.remove(taskId);
    errorCallback?.call(DownloadPoolException('Task cancelled: $taskId'));

    final receivePort = _activeTaskReceivePorts.remove(taskId);
    try {
      receivePort?.close();
    } catch (_) {}

    for (final worker in _workers) {
      if (worker.currentTaskId == taskId) {
        worker.cancelCurrentTask().then((_) {
          if (!_availableWorkers.contains(worker.id)) {
            _availableWorkers.add(worker.id);
          }
          _processQueue();
        });
      }
    }
  }

  void _enqueueTask(_DownloadTask task) {
    _taskQueue.add(task);
    _processQueue();
  }

  void _processQueue() {
    while (_taskQueue.isNotEmpty && _availableWorkers.isNotEmpty) {
      final task = _taskQueue.removeFirst();
      final workerIndex = _availableWorkers.first;
      _availableWorkers.remove(workerIndex);
      final worker = _workers[workerIndex];

      worker.executeTask(task).then((_) {
        _availableWorkers.add(workerIndex);
        _processQueue();
      });
    }
  }

  int get pendingTasks => _taskQueue.length;

  int get activeWorkers => poolSize - _availableWorkers.length;

  void dispose() {
    for (final worker in _workers) {
      worker.dispose();
    }
    _workers.clear();
    _taskQueue.clear();
    _availableWorkers.clear();
    _activeTaskReceivePorts.clear();
    _activeTaskErrorCallbacks.clear();
    downloadTaskCancellation.clear();
    _initialized = false;
  }
}

enum _TaskType { fileDownload, m3u8Download }

class _DownloadTask {
  final String taskId;
  final _TaskType type;
  final dynamic params;
  final SendPort sendPort;

  _DownloadTask({
    required this.taskId,
    required this.type,
    required this.params,
    required this.sendPort,
  });
}

class FileDownloadParams {
  final String taskId;
  final List<PageUrl> pageUrls;
  final int concurrentDownloads;

  /// Connections used for one big video file.
  final int chunks;
  final ItemType itemType;

  FileDownloadParams({
    required this.taskId,
    required this.pageUrls,
    required this.concurrentDownloads,
    this.chunks = 1,
    required this.itemType,
  });
}

class M3u8DownloadParams {
  final String taskId;
  final List<TsInfo> segments;
  final String tempDir;
  final Uint8List? key;
  final Uint8List? iv;
  final int? mediaSequence;
  final int concurrentDownloads;
  final Map<String, String>? headers;
  final ItemType itemType;

  M3u8DownloadParams({
    required this.taskId,
    required this.segments,
    required this.tempDir,
    required this.key,
    required this.iv,
    required this.mediaSequence,
    required this.concurrentDownloads,
    required this.headers,
    required this.itemType,
  });
}

class _PoolWorker {
  final int id;
  late Isolate _isolate;
  late SendPort _sendPort;
  late ReceivePort _receivePort;
  bool _isReady = false;
  String? currentTaskId;
  Completer<void>? _taskCompleter;
  ReceivePort? _currentTaskPort;

  _PoolWorker._(this.id);

  static Future<_PoolWorker> create(int id) async {
    final worker = _PoolWorker._(id);
    await worker._spawn();
    return worker;
  }

  Future<void> _spawn() async {
    _isReady = false;
    _receivePort = ReceivePort();

    _isolate = await Isolate.spawn(
      _workerEntryPoint,
      _WorkerInit(id, _receivePort.sendPort),
    );

    final completer = Completer<SendPort>();
    _receivePort.listen((message) {
      if (message is SendPort) {
        completer.complete(message);
      }
    });

    _sendPort = await completer.future;
    _isReady = true;
  }

  Future<void> executeTask(_DownloadTask task) async {
    while (!_isReady) {
      await Future.delayed(const Duration(milliseconds: 10));
    }

    currentTaskId = task.taskId;
    final completer = Completer<void>();
    _taskCompleter = completer;

    final taskPort = ReceivePort();
    _currentTaskPort = taskPort;

    taskPort.listen((message) {
      task.sendPort.send(message);

      if (message is DownloadComplete || message is Exception) {
        taskPort.close();
        _currentTaskPort = null;
        currentTaskId = null;
        _taskCompleter = null;
        if (!completer.isCompleted) completer.complete();
      }
    });

    _sendPort.send(
      _WorkerTask(
        taskId: task.taskId,
        type: task.type,
        params: task.params,
        replyPort: taskPort.sendPort,
      ),
    );

    return completer.future;
  }

  Future<void> cancelCurrentTask() async {
    if (currentTaskId == null) return;
    currentTaskId = null;

    try {
      _currentTaskPort?.close();
      _currentTaskPort = null;
    } catch (_) {}

    if (_taskCompleter != null && !_taskCompleter!.isCompleted) {
      _taskCompleter!.complete();
      _taskCompleter = null;
    }

    try {
      _isolate.kill(priority: Isolate.immediate);
    } catch (_) {}

    try {
      _receivePort.close();
    } catch (_) {}

    await _spawn();
  }

  void dispose() {
    currentTaskId = null;
    try {
      _currentTaskPort?.close();
      _currentTaskPort = null;
    } catch (_) {}
    try {
      _isolate.kill(priority: Isolate.immediate);
    } catch (_) {}
    try {
      _receivePort.close();
    } catch (_) {}
  }
}

class _WorkerInit {
  final int workerId;
  final SendPort mainPort;
  _WorkerInit(this.workerId, this.mainPort);
}

class _WorkerTask {
  final String taskId;
  final _TaskType type;
  final dynamic params;
  final SendPort replyPort;

  _WorkerTask({
    required this.taskId,
    required this.type,
    required this.params,
    required this.replyPort,
  });
}

void _workerEntryPoint(_WorkerInit init) async {
  HttpOverrides.global = _WorkerHttpOverrides();

  final httpClient = http.Client();

  final receivePort = ReceivePort();

  init.mainPort.send(receivePort.sendPort);

  await for (final message in receivePort) {
    if (message is _WorkerTask) {
      try {
        if (message.type == _TaskType.fileDownload) {
          await _processFileDownload(
            message.params as FileDownloadParams,
            message.replyPort,
            httpClient,
          );
        } else if (message.type == _TaskType.m3u8Download) {
          await _processM3u8Download(
            message.params as M3u8DownloadParams,
            message.replyPort,
            httpClient,
          );
        }
      } catch (e) {
        message.replyPort.send(DownloadPoolException('Task failed', e));
      }
    }
  }
}

const downloadRefused = 'This server refuses downloads. Try another server';

/// How many requests may run at once. Goes down when a site starts to refuse
/// them and slowly back up while everything works.
class DownloadPace {
  final int most;
  int limit;
  int _fine = 0;

  DownloadPace(int most)
      : most = most < 1 ? 1 : most,
        limit = most < 1 ? 1 : most;

  void worked() {
    _ever = true;
    if (limit < most && ++_fine >= 15) {
      limit++;
      _fine = 0;
    }
  }

  void failed(Object? error) {
    _fine = 0;
    if (isRefused(error)) _refused++;
    if (error.toString().contains('HTTP 403')) _forbidden++;
    if (isRefused(error)) limit = limit <= 2 ? 1 : limit ~/ 2;
  }

  int _refused = 0;
  int _forbidden = 0;

  /// Nothing came through and the site keeps saying no, so going on is no use.
  /// "Too many requests" may still pass once it goes slower, so that gets more
  /// time.
  bool get hopeless => !_ever && (_forbidden >= 10 || _refused >= 18);
  bool _ever = false;

  static bool isRefused(Object? error) {
    final text = error.toString();
    return const ['403', '429', '503', '509'].any((c) => text.contains('HTTP $c'));
  }
}

/// Starts the next item as soon as one is done, instead of waiting for a whole
/// group. [work] handles its own errors.
Future<void> runPaced<T>(
  Queue<T> queue,
  DownloadPace pace,
  Future<void> Function(T item) work, {
  required bool Function() cancelled,
}) async {
  final active = <Future<void>>{};
  while (queue.isNotEmpty || active.isNotEmpty) {
    if (cancelled()) {
      await Future.wait(active.toList());
      throw DownloadPoolException('Download cancelled');
    }
    while (queue.isNotEmpty && active.length < pace.limit) {
      late final Future<void> task;
      task = work(queue.removeFirst()).whenComplete(() => active.remove(task));
      active.add(task);
    }
    if (active.isNotEmpty) await Future.any(active.toList());
  }
}

/// Downloads one big file over several connections. Returns null when the site
/// only gives out the whole file at once.
Future<int?> downloadInParts(
  PageUrl page,
  http.Client client, {
  required int connections,
  required bool Function() cancelled,
  required void Function(int received, int total) onProgress,
  int partSize = 8 * 1024 * 1024,
}) async {
  final uri = Uri.parse(page.url);

  Future<http.StreamedResponse> ask(int from, int to) {
    final request = http.Request('GET', uri);
    page.headers?.forEach((name, value) {
      if (name.toLowerCase() != 'range') request.headers[name] = value;
    });
    request.headers['Range'] = 'bytes=$from-$to';
    // A packed answer would not line up with the asked bytes.
    request.headers['Accept-Encoding'] = 'identity';
    return client.send(request).timeout(const Duration(seconds: 30));
  }

  final int total;
  try {
    final probe = await ask(0, 0);
    final range = probe.headers['content-range'] ?? '';
    // Stops here when the site ignores the range and sends everything.
    await probe.stream.listen((_) {}).cancel();
    if (probe.statusCode != 206) return null;
    total = int.tryParse(range.split('/').last.trim()) ?? 0;
  } catch (_) {
    return null;
  }
  if (total < partSize * 2) return null;

  final target = File(page.fileName!);
  await target.parent.create(recursive: true);
  final partial = File('${page.fileName!}.part');
  final empty = await partial.open(mode: FileMode.write);
  await empty.truncate(total);
  await empty.close();

  var received = 0;
  var lastSent = DateTime.fromMillisecondsSinceEpoch(0);
  Object? problem;
  bool stop() => cancelled() || problem != null;

  Future<void> part(int from) async {
    final to = (from + partSize < total ? from + partSize : total) - 1;
    var done = 0;
    try {
      await _withRetry((_) async {
      if (stop()) throw DownloadPoolException('Cancelled');
      final res = await ask(from + done, to);
      if (res.statusCode != 206) {
        await res.stream.listen((_) {}).cancel();
        throw DownloadPoolException('HTTP ${res.statusCode} for a part');
      }
      final out = await partial.open(mode: FileMode.append);
      try {
        await out.setPosition(from + done);
        await for (final bytes
            in res.stream.timeout(const Duration(seconds: 30))) {
          if (stop()) throw DownloadPoolException('Cancelled');
          final room = to - from + 1 - done;
          final piece = bytes.length > room ? bytes.sublist(0, room) : bytes;
          await out.writeFrom(piece);
          done += piece.length;
          received += piece.length;
          final now = DateTime.now();
          if (now.difference(lastSent).inMilliseconds > 200) {
            lastSent = now;
            onProgress(received, total);
          }
          if (done > to - from) break;
        }
      } finally {
        await out.close();
      }
      if (done <= to - from) throw DownloadPoolException('Part ended early');
      }, 3);
    } catch (_) {
      // This part starts over, so what it got doesn't count.
      received -= done;
      rethrow;
    }
  }

  final pace = DownloadPace(connections);
  final tries = <int, int>{};
  final queue = Queue<int>.from([
    for (var from = 0; from < total; from += partSize) from,
  ]);
  try {
    await runPaced<int>(queue, pace, (from) async {
      try {
        await part(from);
        pace.worked();
      } catch (e) {
        if (stop()) return;
        pace.failed(e);
        final tried = tries[from] = (tries[from] ?? 0) + 1;
        final neverWorked = received == 0 && DownloadPace.isRefused(e);
        if (tried > 2 || neverWorked) {
          problem = e;
          queue.clear();
        } else {
          queue.add(from);
        }
      }
    }, cancelled: cancelled);
    if (problem != null) throw problem!;
    await partial.rename(target.path);
    onProgress(total, total);
    return total;
  } catch (e) {
    try {
      if (await partial.exists()) await partial.delete();
    } catch (_) {}
    if (cancelled()) rethrow;
    return null;
  }
}

Future<void> _processFileDownload(
  FileDownloadParams params,
  SendPort replyPort,
  http.Client client,
) async {
  int completed = 0;
  int totalBytes = 0;
  final total = params.pageUrls.length;
  final queue = Queue<PageUrl>.from(params.pageUrls);
  final List<PageUrl> failedPages = [];
  const int maxPasses = 3;
  final pace = DownloadPace(params.concurrentDownloads);

  try {
    for (int pass = 1; pass <= maxPasses; pass++) {
      if (queue.isEmpty && failedPages.isEmpty) break;

      if (pass > 1) {
        if (kDebugMode) {
          print('[DownloadIsolate] Pass ${pass - 1} finished with ${failedPages.length} failed pages. Retrying Pass $pass...');
        }
        await Future.delayed(const Duration(seconds: 1));
        queue.addAll(failedPages);
        failedPages.clear();
      }

      await runPaced<PageUrl>(queue, pace, (pageUrl) async {
        try {
          final bytes = await _downloadFile(
            pageUrl,
            client,
            params.itemType,
            replyPort,
            taskId: params.taskId,
            chunks: params.chunks,
          );
          pace.worked();
          if (params.itemType != ItemType.anime) {
            completed++;
            totalBytes += bytes;
            replyPort.send(
              DownloadProgress(
                completed,
                total,
                params.itemType,
                pageUrl: pageUrl,
                bytes: totalBytes,
              ),
            );
          }
        } catch (error) {
          if (kDebugMode) {
            print('[DownloadIsolate] Page ${pageUrl.fileName} deferred to retry queue (Pass $pass): $error');
          }
          pace.failed(error);
          failedPages.add(pageUrl);
          if (pace.hopeless) queue.clear();
        }
      }, cancelled: () => downloadTaskCancellation[params.taskId] == true);

      if (failedPages.isEmpty) {
        break;
      }
      if (pace.hopeless) throw DownloadPoolException(downloadRefused);
    }

    if (failedPages.isNotEmpty) {
      final names = failedPages.map((p) => path.basename(p.fileName ?? p.url)).join(', ');
      throw DownloadPoolException('Failed pages after $maxPasses passes: $names');
    }

    replyPort.send(DownloadComplete());
  } catch (e) {
    replyPort.send(DownloadPoolException('Download failed', e));
  }
}

Future<int> _downloadFile(
  PageUrl pageUrl,
  http.Client client,
  ItemType itemType,
  SendPort replyPort, {
  String? taskId,
  int chunks = 1,
}) async {
  try {
    if (taskId != null && downloadTaskCancellation[taskId] == true) {
      throw DownloadPoolException('Cancelled');
    }

    if (itemType != ItemType.anime) {
      final response = await _withRetry(
        (_) async {
          if (taskId != null && downloadTaskCancellation[taskId] == true) {
            throw DownloadPoolException('Cancelled');
          }
          final res = await client
              .get(Uri.parse(pageUrl.url), headers: pageUrl.headers)
              .timeout(const Duration(seconds: 30));
          if (res.statusCode != 200) {
            throw DownloadPoolException(
              'HTTP ${res.statusCode} downloading ${pageUrl.url}',
            );
          }
          if (itemType == ItemType.manga) {
            final contentType =
                (res.headers['content-type'] ?? '').toLowerCase();
            final isBadType = contentType.contains('text/html') ||
                contentType.contains('application/json') ||
                contentType.contains('text/plain');
            if (isBadType || res.bodyBytes.length < 32) {
              throw DownloadPoolException(
                'Invalid image response (${contentType.isEmpty ? "unknown" : contentType}) for ${pageUrl.url}',
              );
            }
          }
          return res;
        },
        3,
        tag: pageUrl.fileName,
      );

      final file = File(pageUrl.fileName!);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(response.bodyBytes);
      return response.bodyBytes.length;
    } else {
      if (chunks > 1) {
        final inParts = await downloadInParts(
          pageUrl,
          client,
          connections: chunks,
          cancelled: () =>
              taskId != null && downloadTaskCancellation[taskId] == true,
          onProgress: (received, total) => replyPort.send(
            DownloadProgress(received, total, itemType,
                pageUrl: pageUrl, bytes: received),
          ),
        );
        if (inParts != null) return inParts;
      }
      int received = 0;
      await _withRetry((_) async {
        if (taskId != null && downloadTaskCancellation[taskId] == true) {
          throw DownloadPoolException('Cancelled');
        }
        var request = http.Request('GET', Uri.parse(pageUrl.url));
        request.headers.addAll(pageUrl.headers ?? {});
        http.StreamedResponse response = await client.send(request);
        if (response.statusCode != 200) {
          throw DownloadPoolException(
            'HTTP ${response.statusCode} downloading ${pageUrl.fileName!}',
          );
        }
        int total = response.contentLength ?? 0;
        received = 0;

        final file = File(pageUrl.fileName!);
        await file.parent.create(recursive: true);
        final sink = file.openWrite();
        try {
          await for (var value in response.stream) {
            if (taskId != null && downloadTaskCancellation[taskId] == true) {
              await sink.close();
              if (file.existsSync()) await file.delete();
              throw DownloadPoolException('Cancelled');
            }
            sink.add(value);
            received += value.length;
            try {
              replyPort.send(
                DownloadProgress(
                  received,
                  total,
                  itemType,
                  pageUrl: pageUrl,
                  bytes: received,
                ),
              );
            } catch (_) {}
          }
        } finally {
          await sink.flush();
          await sink.close();
        }
      }, 3);
      return received;
    }
  } catch (e) {
    throw DownloadPoolException(
      'Failed to process file: ${pageUrl.fileName!}',
      e,
    );
  }
}

Future<void> _processM3u8Download(
  M3u8DownloadParams params,
  SendPort replyPort,
  http.Client client,
) async {
  int completed = 0;
  int totalBytes = 0;
  final total = params.segments.length;
  final Queue<TsInfo> queue = Queue<TsInfo>.from(params.segments);
  final List<TsInfo> failedSegments = [];
  int maxPasses = 5;
  final pace = DownloadPace(params.concurrentDownloads);

  try {
    for (int pass = 1; pass <= maxPasses; pass++) {
      if (queue.isEmpty && failedSegments.isEmpty) break;

      if (pass > 1) {
        if (kDebugMode) {
          print('[DownloadIsolate] Pass ${pass - 1} finished with ${failedSegments.length} failed segments. Cooling down 2s before Pass $pass...');
        }
        await Future.delayed(const Duration(seconds: 2));
        queue.addAll(failedSegments);
        failedSegments.clear();
      }

      await runPaced<TsInfo>(queue, pace, (segment) async {
        try {
          final bytes = await _downloadSegment(segment, params, client);
          pace.worked();
          completed++;
          totalBytes += bytes;
          replyPort.send(
            DownloadProgress(
              completed,
              total,
              params.itemType,
              segment: segment,
              bytes: totalBytes,
            ),
          );
        } catch (error) {
          if (kDebugMode) {
            print('[DownloadIsolate] Segment ${segment.name} deferred to retry queue (Pass $pass): $error');
          }
          pace.failed(error);
          failedSegments.add(segment);
          if (pace.hopeless) queue.clear();
        }
      }, cancelled: () => downloadTaskCancellation[params.taskId] == true);

      if (failedSegments.isEmpty) {
        break;
      }
      if (pace.hopeless) throw DownloadPoolException(downloadRefused);
    }

    if (failedSegments.isNotEmpty) {
      final names = failedSegments.map((s) => s.name).join(', ');
      throw DownloadPoolException('Failed segments after $maxPasses passes: $names');
    }

    replyPort.send(DownloadComplete());
  } catch (e) {
    replyPort.send(DownloadPoolException('M3U8 download failed', e));
  }
}

Future<int> _downloadSegment(
  TsInfo ts,
  M3u8DownloadParams params,
  http.Client client,
) async {
  try {
    if (downloadTaskCancellation[params.taskId] == true) {
      throw DownloadPoolException('Cancelled');
    }
    final file = File(path.join(params.tempDir, '${ts.name}.ts'));
    if (file.existsSync() && file.lengthSync() > 0) {
      if (kDebugMode) {
        print('[DownloadIsolate] Skipped ${ts.name} (already downloaded)');
      }
      return file.lengthSync();
    }
    await file.parent.create(recursive: true);

    await _withRetry((attempt) async {
      if (downloadTaskCancellation[params.taskId] == true) {
        throw DownloadPoolException('Cancelled');
      }
      if (kDebugMode) {
        print('[DownloadIsolate] Downloading ${ts.name} (attempt $attempt) -> ${ts.url}');
      }
      final request = http.Request('GET', Uri.parse(ts.url));
      if (params.headers != null) {
        request.headers.addAll(params.headers!);
      }
      final response =
          await client.send(request).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        throw DownloadPoolException('HTTP ${response.statusCode} downloading ${ts.name}');
      }
      final sink = file.openWrite();
      try {
        await for (var chunk
            in response.stream.timeout(const Duration(seconds: 30))) {
          if (downloadTaskCancellation[params.taskId] == true) {
            await sink.close();
            if (file.existsSync()) await file.delete();
            throw DownloadPoolException('Cancelled');
          }
          sink.add(chunk);
        }
      } finally {
        await sink.flush();
        await sink.close();
      }
    }, 2, tag: ts.name);

    final segKey = ts.key ?? params.key;
    final segIv = ts.iv ?? params.iv;
    if (segKey != null) {
      final bytes = await file.readAsBytes();
      final indexStr = ts.name.split('TS_').last;
      final index = int.parse(indexStr);
      final decrypted = _aesDecrypt(
        (params.mediaSequence ?? 1) + (index - 1),
        bytes,
        segKey,
        iv: segIv,
      );
      await file.writeAsBytes(decrypted);
    }
    if (kDebugMode) {
      print('[DownloadIsolate] Successfully downloaded ${ts.name}');
    }
    return file.existsSync() ? file.lengthSync() : 0;
  } catch (e) {
    if (kDebugMode) {
      print('[DownloadIsolate] Error downloading segment ${ts.name}: $e');
    }
    // A half written piece would be taken for a finished one on the next try.
    try {
      final broken = File(path.join(params.tempDir, '${ts.name}.ts'));
      if (broken.existsSync()) broken.deleteSync();
    } catch (_) {}
    throw DownloadPoolException('Failed to process segment: ${ts.name}', e);
  }
}

Uint8List _aesDecrypt(
  int sequence,
  Uint8List encrypted,
  Uint8List key, {
  Uint8List? iv,
}) {
  try {
    if (iv == null) {
      iv = Uint8List(16);
      ByteData.view(iv.buffer).setUint64(8, sequence);
    }
    final cipher = CBCBlockCipher(AESEngine())
      ..init(false, ParametersWithIV(KeyParameter(key), iv));

    final blockSize = cipher.blockSize;
    final out = Uint8List(encrypted.length);
    for (int offset = 0; offset < encrypted.length; offset += blockSize) {
      cipher.processBlock(encrypted, offset, out, offset);
    }

    final padLen = out.last;
    if (padLen > 0 && padLen <= blockSize) {
      return out.sublist(0, out.length - padLen);
    }
    return out;
  } catch (e) {
    throw DownloadPoolException('Decryption failed', e);
  }
}

Future<T> _withRetry<T>(
  Future<T> Function(int attempt) operation,
  int maxRetries, {
  String? tag,
}) async {
  int attempts = 0;
  while (true) {
    try {
      attempts++;
      return await operation(attempts);
    } catch (e) {
      if (kDebugMode && tag != null) {
        print('[DownloadIsolate] Attempt $attempts/$maxRetries failed for $tag: $e');
      }
      if (attempts >= maxRetries) {
        throw DownloadPoolException(
          'Operation failed after $maxRetries attempts for ${tag ?? "task"}',
          e,
        );
      }
      await Future.delayed(Duration(milliseconds: 500 * (1 << (attempts - 1))));
    }
  }
}

class DownloadPoolException implements Exception {
  final String message;
  final dynamic originalError;

  DownloadPoolException(this.message, [this.originalError]);

  @override
  String toString() =>
      'DownloadPoolException: $message${originalError != null ? ' ($originalError)' : ''}';
}
