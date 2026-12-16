package dev.flutter.multipleflutters

import android.content.Context
import android.os.Build
import android.os.Process
import android.util.Log
import io.flutter.embedding.engine.FlutterJNI
import io.flutter.embedding.engine.deferredcomponents.DeferredComponentManager
import io.flutter.embedding.engine.loader.ApplicationInfoLoader
import io.flutter.embedding.engine.systemchannels.DeferredComponentChannel
import java.io.File

/** Loads AOT parts already packaged in the app's APK. */
internal class LocalDeferredLibraryManager(
    private val context: Context,
    private val flutterJNI: FlutterJNI? = null,
) : DeferredComponentManager {
    override fun setJNI(flutterJNI: FlutterJNI?) {
        // The injector supplies one registrar, but requests carry only a unit ID.
        // Bind a separate manager to each JNI, including JNI instances created by spawn().
        if (this.flutterJNI == null && flutterJNI != null) {
            flutterJNI.setDeferredComponentManager(LocalDeferredLibraryManager(context, flutterJNI))
            Log.i(TAG, "setJNI target=${identity(flutterJNI)}")
        }
    }

    override fun setDeferredComponentChannel(channel: DeferredComponentChannel?) = Unit

    override fun installDeferredComponent(loadingUnitId: Int, componentName: String?) {
        loadDartLibrary(loadingUnitId, componentName)
    }

    override fun loadDartLibrary(loadingUnitId: Int, componentName: String?) {
        if (loadingUnitId < 0) return
        val jni = checkNotNull(flutterJNI)
        val appInfo = ApplicationInfoLoader.load(context)
        val name = "${appInfo.aotSharedLibraryName}-$loadingUnitId.part.so"
        val contextInfo = context.applicationInfo
        val abis = if (Process.is64Bit()) Build.SUPPORTED_64_BIT_ABIS else Build.SUPPORTED_32_BIT_ABIS
        val apkPaths = listOf(contextInfo.sourceDir) + contextInfo.splitSourceDirs.orEmpty()
        val searchPaths = buildList {
            add(name)
            contextInfo.nativeLibraryDir?.let { add(File(it, name).absolutePath) }
            for (apk in apkPaths) {
                for (abi in abis) add("$apk!/lib/$abi/$name")
            }
        }.distinct()
        Log.i(TAG, "load unit=$loadingUnitId component=$componentName target=${identity(jni)} attached=${jni.isAttached} paths=$searchPaths")
        jni.loadDartDeferredLibrary(loadingUnitId, searchPaths.toTypedArray())
    }

    override fun getDeferredComponentInstallState(loadingUnitId: Int, componentName: String?) = ""
    override fun loadAssets(loadingUnitId: Int, componentName: String?) = Unit
    override fun uninstallDeferredComponent(loadingUnitId: Int, componentName: String?) = true
    override fun destroy() = Unit

    private fun identity(jni: FlutterJNI?): String =
        jni?.let { Integer.toHexString(System.identityHashCode(it)) } ?: "null"

    private companion object {
        const val TAG = "DeferredRepro"
    }
}
