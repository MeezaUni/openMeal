"""Generate a deterministic Xcode project using only Python's standard library."""
from pathlib import Path
import hashlib
ROOT = Path(__file__).resolve().parent.parent
objects = {}
def ident(name): return hashlib.sha1(name.encode()).hexdigest()[:24].upper()
def q(value): return '"' + str(value).replace('\\', '\\\\').replace('"', '\\"') + '"'
def arr(values): return '(' + ', '.join(values) + (',' if values else '') + ')'
def obj(object_key, isa, **attrs):
    uid = ident(object_key)
    objects[uid] = {'isa': isa, **attrs}
    return uid

def configurations(name, settings):
    cs=[]
    for mode in ['Debug', 'Release']:
        s={**settings, 'SWIFT_OPTIMIZATION_LEVEL': q('-Onone' if mode=='Debug' else '-O'), 'ENABLE_TESTABILITY': 'YES' if mode=='Debug' else 'NO', 'ONLY_ACTIVE_ARCH': 'YES' if mode=='Debug' else 'NO'}
        s['SWIFT_ACTIVE_COMPILATION_CONDITIONS']=q('$(inherited) DEBUG' if mode=='Debug' else '$(inherited)')
        cs.append(obj(name+mode,'XCBuildConfiguration',buildSettings=s,name=q(mode)))
    return obj(name+'ConfigList','XCConfigurationList',buildConfigurations=arr(cs),defaultConfigurationIsVisible='0',defaultConfigurationName=q('Release'))

products=[]; groups=[]; target_ids=[]
core=obj('core','XCSwiftPackageProductDependency',productName=q('OpenMealCore'))
package=obj('package','XCLocalSwiftPackageReference',relativePath=q('.'))
app_id=ident('target-openMeal')
for name, folder, producttype, extension in [('openMeal','openMeal','application','app'),('openMealTests','openMealTests','bundle.unit-test','xctest'),('openMealUITests','openMealUITests','bundle.ui-testing','xctest')]:
    refs=[]; builds=[]; resourcebuilds=[]
    for file in sorted((ROOT/folder).rglob('*.swift')):
        relative=file.relative_to(ROOT).as_posix()
        ref=obj(relative,'PBXFileReference',lastKnownFileType='sourcecode.swift',path=q(relative),sourceTree=q('SOURCE_ROOT'))
        refs.append(ref)
        builds.append(obj('build-'+relative,'PBXBuildFile',fileRef=ref))
    if name=='openMeal':
        asset='openMeal/Resources/Assets.xcassets'
        assetref=obj(asset,'PBXFileReference',lastKnownFileType='folder.assetcatalog',path=q(asset),sourceTree=q('SOURCE_ROOT'))
        refs.append(assetref)
        resourcebuilds.append(obj('build-'+asset,'PBXBuildFile',fileRef=assetref))
    if name=='openMealUITests':
        for file in sorted((ROOT/folder/'Fixtures').glob('*.json')):
            relative=file.relative_to(ROOT).as_posix()
            ref=obj(relative,'PBXFileReference',lastKnownFileType='text.json',path=q(relative),sourceTree=q('SOURCE_ROOT'))
            refs.append(ref)
            resourcebuilds.append(obj('build-'+relative,'PBXBuildFile',fileRef=ref))
    groups.append(obj('group-'+name,'PBXGroup',children=arr(refs),name=q(name),sourceTree=q('<group>')))
    product=obj('product-'+name,'PBXFileReference',explicitFileType=q('wrapper.application' if extension=='app' else 'wrapper.cfbundle'),includeInIndex='0',path=q(name+'.'+extension),sourceTree=q('BUILT_PRODUCTS_DIR'))
    products.append(product)
    sourcephase=obj('source-'+name,'PBXSourcesBuildPhase',buildActionMask='2147483647',files=arr(builds),runOnlyForDeploymentPostprocessing='0')
    frameworkfiles=[]
    if name != 'openMealUITests': frameworkfiles.append(obj('framework-'+name,'PBXBuildFile',productRef=core))
    frameworkphase=obj('frameworks-'+name,'PBXFrameworksBuildPhase',buildActionMask='2147483647',files=arr(frameworkfiles),runOnlyForDeploymentPostprocessing='0')
    resourcephase=obj('resources-'+name,'PBXResourcesBuildPhase',buildActionMask='2147483647',files=arr(resourcebuilds),runOnlyForDeploymentPostprocessing='0')
    settings={'PRODUCT_NAME':q('$(TARGET_NAME)'), 'PRODUCT_BUNDLE_IDENTIFIER':q('app.openmeal.personal' + ('.tests' if name=='openMealTests' else '.uitests' if name=='openMealUITests' else '')), 'SWIFT_VERSION':q('6.0'), 'IPHONEOS_DEPLOYMENT_TARGET':q('18.0'), 'TARGETED_DEVICE_FAMILY':q('1'), 'CODE_SIGN_STYLE':q('Automatic'), 'GENERATE_INFOPLIST_FILE':'YES', 'SDKROOT':q('iphoneos'), 'SUPPORTED_PLATFORMS':q('iphoneos iphonesimulator'), 'SWIFT_STRICT_CONCURRENCY':q('complete')}
    dependencies=[]
    if name=='openMeal':
        settings.update({'GENERATE_INFOPLIST_FILE':'NO','INFOPLIST_FILE':q('openMeal/Resources/Info.plist'), 'ENABLE_PREVIEWS':'YES', 'MARKETING_VERSION':q('0.4.0'),'CURRENT_PROJECT_VERSION':q('5'),'SUPPORTS_MACCATALYST':'NO','ASSETCATALOG_COMPILER_APPICON_NAME':q('AppIcon')})
    else:
        proxy=obj('proxy-'+name,'PBXContainerItemProxy',containerPortal=ident('project'),proxyType='1',remoteGlobalIDString=app_id,remoteInfo=q('openMeal'))
        dependencies.append(obj('dependency-'+name,'PBXTargetDependency',target=app_id,targetProxy=proxy))
        if name=='openMealTests': settings.update({'TEST_HOST':q('$(BUILT_PRODUCTS_DIR)/openMeal.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/openMeal'),'BUNDLE_LOADER':q('$(TEST_HOST)')})
        else: settings['TEST_TARGET_NAME']=q('openMeal')
    config=configurations(name,settings)
    target=obj('target-'+name,'PBXNativeTarget',buildConfigurationList=config,buildPhases=arr([sourcephase,frameworkphase,resourcephase]),buildRules='()',dependencies=arr(dependencies),name=q(name),packageProductDependencies=arr([core] if name!='openMealUITests' else []),productName=q(name),productReference=product,productType=q('com.apple.product-type.'+producttype))
    target_ids.append(target)
productgroup=obj('products','PBXGroup',children=arr(products),name=q('Products'),sourceTree=q('<group>'))
main=obj('main','PBXGroup',children=arr(groups+[productgroup]),sourceTree=q('<group>'))
projectconfig=configurations('project',{'CLANG_ENABLE_MODULES':'YES','SWIFT_VERSION':q('6.0'),'IPHONEOS_DEPLOYMENT_TARGET':q('18.0'),'ENABLE_USER_SCRIPT_SANDBOXING':'YES','DEBUG_INFORMATION_FORMAT':q('dwarf-with-dsym')})
project=obj('project','PBXProject',attributes={'BuildIndependentTargetsInParallel':'YES','LastUpgradeCheck':'2620','TargetAttributes':{app_id:{'CreatedOnToolsVersion':q('26.2')},ident('target-openMealTests'):{'TestTargetID':app_id},ident('target-openMealUITests'):{'TestTargetID':app_id}}},buildConfigurationList=projectconfig,compatibilityVersion=q('Xcode 14.0'),developmentRegion=q('en'),hasScannedForEncodings='0',knownRegions=arr([q('en'),q('Base')]),mainGroup=main,packageReferences=arr([package]),productRefGroup=productgroup,projectDirPath=q(''),projectRoot=q(''),targets=arr(target_ids))
def render(value, depth=0):
    if isinstance(value,dict): return '{\n'+'\n'.join('\t'*(depth+1)+str(k)+' = '+render(v,depth+1)+';' for k,v in value.items())+'\n'+'\t'*depth+'}'
    return value
out='// !$*UTF8*$!\n'+render({'archiveVersion':'1','classes':{},'objectVersion':'56','objects':objects,'rootObject':project})+'\n'
proj=ROOT/'openMeal.xcodeproj'; proj.mkdir(exist_ok=True)
(proj/'project.pbxproj').write_text(out,encoding='utf-8',newline='\n')
schemes=proj/'xcshareddata'/'xcschemes'; schemes.mkdir(parents=True,exist_ok=True)
def ref(name): return f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{ident("target-"+name)}" BuildableName="{name}.{"app" if name=="openMeal" else "xctest"}" BlueprintName="{name}" ReferencedContainer="container:openMeal.xcodeproj"/>'
scheme=f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2620" version="1.7">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{ref('openMeal')}</BuildActionEntry></BuildActionEntries></BuildAction>
<TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"><Testables><TestableReference skipped="NO">{ref('openMealTests')}</TestableReference><TestableReference skipped="NO">{ref('openMealUITests')}</TestableReference></Testables></TestAction>
<LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{ref('openMeal')}</BuildableProductRunnable></LaunchAction>
<ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES"><BuildableProductRunnable runnableDebuggingMode="0">{ref('openMeal')}</BuildableProductRunnable></ProfileAction><AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
'''
(schemes/'openMeal.xcscheme').write_text(scheme,encoding='utf-8',newline='\n')
print(f'Generated {proj} ({len(objects)} objects)')
