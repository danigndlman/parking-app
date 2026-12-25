# CarPlay

`ParkAndRide/CarPlay/CarPlayScene.swift` is ready and switched off. It has never run, because CarPlay needs a permission that Apple gives to each app.

To switch it on:

1. With an Apple Developer account, ask for the CarPlay entitlement at https://developer.apple.com/carplay/ and choose the parking category. Apple reviews each request.
2. In `project.yml`, add `com.apple.developer.carplay-parking: true` to the app's entitlements, and use the provisioning profile that has it.
3. In `project.yml`, add to the app's Info properties, and run `xcodegen`:

   ```yaml
   UIApplicationSceneManifest:
     UIApplicationSupportsMultipleScenes: true
     UISceneConfigurations:
       CPTemplateApplicationSceneSessionRoleApplication:
         - UISceneClassName: CPTemplateApplicationScene
           UISceneConfigurationName: CarPlay
           UISceneDelegateClassName: $(PRODUCT_MODULE_NAME).CarPlayScene
   ```
4. In the simulator, open I/O > External Displays > CarPlay. Then test in a car.

What it shows: up to 12 of the nearest places with how full they are. The drive opens in Apple Maps, because Apple allows parking apps a list of places and not a driving map of their own.
