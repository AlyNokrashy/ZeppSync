#!/bin/bash
OLD_NAME="GooseSwift"
NEW_NAME="ZeppSync"

# 1. Update project.pbxproj
sed -i '' "s/$OLD_NAME/$NEW_NAME/g" "$OLD_NAME.xcodeproj/project.pbxproj"

# 2. Update scheme file content
sed -i '' "s/$OLD_NAME/$NEW_NAME/g" "$OLD_NAME.xcodeproj/xcshareddata/xcschemes/$OLD_NAME.xcscheme"

# 3. Update source file contents
find "./$OLD_NAME" -type f -name "*.swift" -exec sed -i '' "s/$OLD_NAME/$NEW_NAME/g" {} +

# 4. Rename files
mv "$OLD_NAME.xcodeproj/xcshareddata/xcschemes/$OLD_NAME.xcscheme" "$OLD_NAME.xcodeproj/xcshareddata/xcschemes/$NEW_NAME.xcscheme"
mv "./$OLD_NAME/${OLD_NAME}App.swift" "./$OLD_NAME/${NEW_NAME}App.swift"
mv "./$OLD_NAME/${OLD_NAME}-Bridging-Header.h" "./$OLD_NAME/${NEW_NAME}-Bridging-Header.h"
mv "./$OLD_NAME/${OLD_NAME}.entitlements" "./$OLD_NAME/${NEW_NAME}.entitlements"

# 5. Rename directories
mv "./$OLD_NAME.xcodeproj" "./$NEW_NAME.xcodeproj"
mv "./$OLD_NAME" "./$NEW_NAME"

echo "Done renaming"
