#!/usr/bin/env node
/**
 * 生成 ShengBei.xcodeproj（objectVersion 77，使用 Xcode 16 的同步文件夹 PBXFileSystemSynchronizedRootGroup）。
 *
 * 作用：不依赖 XcodeGen / Mac，只要在 Windows 上跑 `node tools/make_xcodeproj.js` 就能重建工程文件。
 * 新增 / 删除 ShengBei/ 下的 .swift 文件不需要改这里：同步文件夹会自动收录。
 * 只有新增顶层目录（比如 Tests）或改 target 构建设置时才需要改这个脚本。
 */
const fs = require('fs');
const path = require('path');

const root = path.resolve(__dirname, '..');
const projectName = 'ShengBei';
const bundleId = 'com.example.shengbei';
const deploymentTarget = '18.0';

const hex = (n) => n.toString(16).toUpperCase().padStart(24, '0');
const id = {
  productRef: hex(1),
  syncGroup: hex(2),
  frameworks: hex(3),
  mainGroup: hex(4),
  configGroup: hex(5),
  productsGroup: hex(6),
  infoPlist: hex(7),
  target: hex(8),
  targetConfigList: hex(9),
  sources: hex(10),
  resources: hex(11),
  project: hex(12),
  projectConfigList: hex(13),
  projectDebug: hex(14),
  projectRelease: hex(15),
  targetDebug: hex(16),
  targetRelease: hex(17),
  testProductRef: hex(18),
  testSyncGroup: hex(19),
  testTarget: hex(20),
  testTargetConfigList: hex(21),
  testSources: hex(22),
  testFrameworks: hex(23),
  testResources: hex(24),
  testDebug: hex(25),
  testRelease: hex(26),
  testDependency: hex(27),
  testProxy: hex(28),
  modelRef: hex(29),
  modelBuildFile: hex(30),
  resourcesGroup: hex(31),
};

const commonProjectSettings = `
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ANALYZER_NONNULL = YES;
				CLANG_CXX_LANGUAGE_STANDARD = "gnu++20";
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				CLANG_ENABLE_OBJC_WEAK = YES;
				CLANG_WARN_BOOL_CONVERSION = YES;
				CLANG_WARN_CONSTANT_CONVERSION = YES;
				CLANG_WARN_DOCUMENTATION_COMMENTS = YES;
				CLANG_WARN_EMPTY_BODY = YES;
				CLANG_WARN_ENUM_CONVERSION = YES;
				CLANG_WARN_INFINITE_RECURSION = YES;
				CLANG_WARN_INT_CONVERSION = YES;
				CLANG_WARN_UNREACHABLE_CODE = YES;
				CLANG_WARN__DUPLICATE_METHOD_MATCH = YES;
				COPY_PHASE_STRIP = NO;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				ENABLE_USER_SCRIPT_SANDBOXING = YES;
				GCC_C_LANGUAGE_STANDARD = gnu17;
				GCC_NO_COMMON_BLOCKS = YES;
				GCC_WARN_64_TO_32_BIT_CONVERSION = YES;
				GCC_WARN_ABOUT_RETURN_TYPE = YES_ERROR;
				GCC_WARN_UNDECLARED_SELECTOR = YES;
				GCC_WARN_UNINITIALIZED_AUTOS = YES_AGGRESSIVE;
				GCC_WARN_UNUSED_FUNCTION = YES;
				GCC_WARN_UNUSED_VARIABLE = YES;
				IPHONEOS_DEPLOYMENT_TARGET = ${deploymentTarget};
				LOCALIZATION_PREFERS_STRING_CATALOGS = YES;
				MTL_FAST_MATH = YES;
				SDKROOT = iphoneos;`;

const targetSettings = `
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				DEVELOPMENT_TEAM = "";
				ENABLE_PREVIEWS = YES;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = Config/Info.plist;
				IPHONEOS_DEPLOYMENT_TARGET = ${deploymentTarget};
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = ${bundleId};
				PRODUCT_NAME = "$(TARGET_NAME)";
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SUPPORTS_MACCATALYST = NO;
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_STRICT_CONCURRENCY = minimal;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = 1;`;

const testTargetSettings = `
				BUNDLE_LOADER = "$(TEST_HOST)";
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				DEVELOPMENT_TEAM = "";
				GENERATE_INFOPLIST_FILE = YES;
				IPHONEOS_DEPLOYMENT_TARGET = ${deploymentTarget};
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = ${bundleId}.tests;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SWIFT_EMIT_LOC_STRINGS = NO;
				SWIFT_STRICT_CONCURRENCY = minimal;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = 1;
				TEST_HOST = "$(BUILT_PRODUCTS_DIR)/${projectName}.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/${projectName}";`;

const pbxproj = `// !$*UTF8*$!
{
	archiveVersion = 1;
	classes = {
	};
	objectVersion = 77;
	objects = {

/* Begin PBXFileReference section */
		${id.productRef} /* ${projectName}.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = ${projectName}.app; sourceTree = BUILT_PRODUCTS_DIR; };
		${id.testProductRef} /* ${projectName}Tests.xctest */ = {isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = ${projectName}Tests.xctest; sourceTree = BUILT_PRODUCTS_DIR; };
		${id.infoPlist} /* Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; };
		${id.modelRef} /* jiaobei.glb */ = {isa = PBXFileReference; lastKnownFileType = file; path = jiaobei.glb; sourceTree = "<group>"; };
/* End PBXFileReference section */

/* Begin PBXBuildFile section */
		${id.modelBuildFile} /* jiaobei.glb in Resources */ = {isa = PBXBuildFile; fileRef = ${id.modelRef} /* jiaobei.glb */; };
/* End PBXBuildFile section */

/* Begin PBXContainerItemProxy section */
		${id.testProxy} /* PBXContainerItemProxy */ = {
			isa = PBXContainerItemProxy;
			containerPortal = ${id.project} /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = ${id.target};
			remoteInfo = ${projectName};
		};
/* End PBXContainerItemProxy section */

/* Begin PBXFileSystemSynchronizedRootGroup section */
		${id.syncGroup} /* ${projectName} */ = {
			isa = PBXFileSystemSynchronizedRootGroup;
			path = ${projectName};
			sourceTree = "<group>";
		};
		${id.testSyncGroup} /* ${projectName}Tests */ = {
			isa = PBXFileSystemSynchronizedRootGroup;
			path = ${projectName}Tests;
			sourceTree = "<group>";
		};
/* End PBXFileSystemSynchronizedRootGroup section */

/* Begin PBXFrameworksBuildPhase section */
		${id.frameworks} /* Frameworks */ = {
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
		${id.testFrameworks} /* Frameworks */ = {
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		${id.mainGroup} = {
			isa = PBXGroup;
			children = (
				${id.syncGroup} /* ${projectName} */,
				${id.testSyncGroup} /* ${projectName}Tests */,
				${id.configGroup} /* Config */,
				${id.resourcesGroup} /* Resources */,
				${id.productsGroup} /* Products */,
			);
			sourceTree = "<group>";
		};
		${id.resourcesGroup} /* Resources */ = {
			isa = PBXGroup;
			children = (
				${id.modelRef} /* jiaobei.glb */,
			);
			path = Resources;
			sourceTree = "<group>";
		};
		${id.configGroup} /* Config */ = {
			isa = PBXGroup;
			children = (
				${id.infoPlist} /* Info.plist */,
			);
			path = Config;
			sourceTree = "<group>";
		};
		${id.productsGroup} /* Products */ = {
			isa = PBXGroup;
			children = (
				${id.productRef} /* ${projectName}.app */,
				${id.testProductRef} /* ${projectName}Tests.xctest */,
			);
			name = Products;
			sourceTree = "<group>";
		};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		${id.target} /* ${projectName} */ = {
			isa = PBXNativeTarget;
			buildConfigurationList = ${id.targetConfigList} /* Build configuration list for PBXNativeTarget "${projectName}" */;
			buildPhases = (
				${id.sources} /* Sources */,
				${id.frameworks} /* Frameworks */,
				${id.resources} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			fileSystemSynchronizedGroups = (
				${id.syncGroup} /* ${projectName} */,
			);
			name = ${projectName};
			packageProductDependencies = (
			);
			productName = ${projectName};
			productReference = ${id.productRef} /* ${projectName}.app */;
			productType = "com.apple.product-type.application";
		};
		${id.testTarget} /* ${projectName}Tests */ = {
			isa = PBXNativeTarget;
			buildConfigurationList = ${id.testTargetConfigList} /* Build configuration list for PBXNativeTarget "${projectName}Tests" */;
			buildPhases = (
				${id.testSources} /* Sources */,
				${id.testFrameworks} /* Frameworks */,
				${id.testResources} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
				${id.testDependency} /* PBXTargetDependency */,
			);
			fileSystemSynchronizedGroups = (
				${id.testSyncGroup} /* ${projectName}Tests */,
			);
			name = ${projectName}Tests;
			packageProductDependencies = (
			);
			productName = ${projectName}Tests;
			productReference = ${id.testProductRef} /* ${projectName}Tests.xctest */;
			productType = "com.apple.product-type.bundle.unit-test";
		};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		${id.project} /* Project object */ = {
			isa = PBXProject;
			attributes = {
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1600;
				LastUpgradeCheck = 1600;
				TargetAttributes = {
					${id.target} = {
						CreatedOnToolsVersion = 16.0;
					};
					${id.testTarget} = {
						CreatedOnToolsVersion = 16.0;
						TestTargetID = ${id.target};
					};
				};
			};
			buildConfigurationList = ${id.projectConfigList} /* Build configuration list for PBXProject "${projectName}" */;
			developmentRegion = "zh-Hans";
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
				"zh-Hans",
			);
			mainGroup = ${id.mainGroup};
			minimizedProjectReferenceProxies = 1;
			preferredProjectObjectVersion = 77;
			productRefGroup = ${id.productsGroup} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				${id.target} /* ${projectName} */,
				${id.testTarget} /* ${projectName}Tests */,
			);
		};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		${id.resources} /* Resources */ = {
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				${id.modelBuildFile} /* jiaobei.glb in Resources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
		${id.testResources} /* Resources */ = {
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		${id.sources} /* Sources */ = {
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
		${id.testSources} /* Sources */ = {
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXSourcesBuildPhase section */

/* Begin PBXTargetDependency section */
		${id.testDependency} /* PBXTargetDependency */ = {
			isa = PBXTargetDependency;
			target = ${id.target} /* ${projectName} */;
			targetProxy = ${id.testProxy} /* PBXContainerItemProxy */;
		};
/* End PBXTargetDependency section */

/* Begin XCBuildConfiguration section */
		${id.projectDebug} /* Debug */ = {
			isa = XCBuildConfiguration;
			buildSettings = {${commonProjectSettings}
				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_TESTABILITY = YES;
				GCC_DYNAMIC_NO_PIC = NO;
				GCC_OPTIMIZATION_LEVEL = 0;
				GCC_PREPROCESSOR_DEFINITIONS = (
					"DEBUG=1",
					"$(inherited)",
				);
				MTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;
				ONLY_ACTIVE_ARCH = YES;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG $(inherited)";
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
			};
			name = Debug;
		};
		${id.projectRelease} /* Release */ = {
			isa = XCBuildConfiguration;
			buildSettings = {${commonProjectSettings}
				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				ENABLE_NS_ASSERTIONS = NO;
				MTL_ENABLE_DEBUG_INFO = NO;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_OPTIMIZATION_LEVEL = "-O";
				VALIDATE_PRODUCT = YES;
			};
			name = Release;
		};
		${id.targetDebug} /* Debug */ = {
			isa = XCBuildConfiguration;
			buildSettings = {${targetSettings}
			};
			name = Debug;
		};
		${id.targetRelease} /* Release */ = {
			isa = XCBuildConfiguration;
			buildSettings = {${targetSettings}
			};
			name = Release;
		};
		${id.testDebug} /* Debug */ = {
			isa = XCBuildConfiguration;
			buildSettings = {${testTargetSettings}
			};
			name = Debug;
		};
		${id.testRelease} /* Release */ = {
			isa = XCBuildConfiguration;
			buildSettings = {${testTargetSettings}
			};
			name = Release;
		};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		${id.projectConfigList} /* Build configuration list for PBXProject "${projectName}" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				${id.projectDebug} /* Debug */,
				${id.projectRelease} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		};
		${id.targetConfigList} /* Build configuration list for PBXNativeTarget "${projectName}" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				${id.targetDebug} /* Debug */,
				${id.targetRelease} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		};
		${id.testTargetConfigList} /* Build configuration list for PBXNativeTarget "${projectName}Tests" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				${id.testDebug} /* Debug */,
				${id.testRelease} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		};
/* End XCConfigurationList section */
	};
	rootObject = ${id.project} /* Project object */;
}
`;

const scheme = `<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1600"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "${id.target}"
               BuildableName = "${projectName}.app"
               BlueprintName = "${projectName}"
               ReferencedContainer = "container:${projectName}.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES"
      shouldAutocreateTestPlan = "YES">
      <Testables>
         <TestableReference
            skipped = "NO"
            parallelizable = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "${id.testTarget}"
               BuildableName = "${projectName}Tests.xctest"
               BlueprintName = "${projectName}Tests"
               ReferencedContainer = "container:${projectName}.xcodeproj">
            </BuildableReference>
         </TestableReference>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "${id.target}"
            BuildableName = "${projectName}.app"
            BlueprintName = "${projectName}"
            ReferencedContainer = "container:${projectName}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "${id.target}"
            BuildableName = "${projectName}.app"
            BlueprintName = "${projectName}"
            ReferencedContainer = "container:${projectName}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
`;

const projectDir = path.join(root, `${projectName}.xcodeproj`);
const schemeDir = path.join(projectDir, 'xcshareddata', 'xcschemes');
fs.mkdirSync(schemeDir, { recursive: true });
fs.writeFileSync(path.join(projectDir, 'project.pbxproj'), pbxproj, 'utf8');
fs.writeFileSync(path.join(schemeDir, `${projectName}.xcscheme`), scheme, 'utf8');
console.log(`Generated ${projectDir} (${projectName}.xcodeproj)`);
console.log(`Target id: ${id.target}`);
