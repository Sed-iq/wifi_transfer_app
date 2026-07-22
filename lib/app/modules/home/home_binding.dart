import 'package:get/get.dart';

import '../../data/services/file_server_service.dart';
import '../../data/services/filesystem_service.dart';
import '../../data/services/network_service.dart';
import 'home_controller.dart';

/// Wires up the dependencies for the home screen. Services are registered
/// as lazy singletons so the same instances (and, crucially, the same
/// running server) persist across rebuilds of the view.
class HomeBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<NetworkService>(() => NetworkService(), fenix: true);
    Get.lazyPut<FilesystemService>(() => FilesystemService(), fenix: true);
    Get.lazyPut<FileServerService>(
      () => FileServerService(Get.find<FilesystemService>()),
      fenix: true,
    );
    Get.lazyPut<HomeController>(
      () => HomeController(
        networkService: Get.find<NetworkService>(),
        filesystemService: Get.find<FilesystemService>(),
        fileServerService: Get.find<FileServerService>(),
      ),
      fenix: true,
    );
  }
}
