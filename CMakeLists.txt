cmake_minimum_required(VERSION 3.16)

project(EBoatHMI VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 REQUIRED COMPONENTS Quick QuickControls2 Multimedia Svg SerialPort SerialBus Network)

# Selects the default window presentation. OFF gives the 1024x768 development
# window; ON boots straight into the frameless fullscreen kiosk panel. Either
# mode can still be forced per launch with --kiosk / --development.
option(EBOATHMI_PRODUCTION_MODE "Start in fullscreen kiosk panel mode" OFF)
option(EBOATHMI_ENABLE_WEBENGINE "Enable Qt WebEngine for entertainment web content" ON)

if (EBOATHMI_ENABLE_WEBENGINE)
    find_package(Qt6 COMPONENTS WebEngineQuick QUIET)
endif()

if (Qt6_VERSION VERSION_GREATER_EQUAL "6.8.0")
    qt_standard_project_setup(REQUIRES 6.8)
elseif (Qt6_VERSION VERSION_GREATER_EQUAL "6.5.0")
    qt_standard_project_setup(REQUIRES 6.5)
else()
    qt_standard_project_setup()
endif()

# Content of downloaded design from Figma to Qt or similar
if (EXISTS "${CMAKE_CURRENT_LIST_DIR}/importedcontent/CMakeLists.txt")
    add_subdirectory(${CMAKE_CURRENT_LIST_DIR}/importedcontent)
endif()

qt_add_executable(appEBoatHMI
    main.cpp
)

# Must be set before qt_add_qml_module() so the qmldir entry is generated
# as a singleton.
set_source_files_properties(qml/Theme.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
)

set(OPTIONAL_WEBENGINE_QML "")
if (Qt6WebEngineQuick_FOUND)
    list(APPEND OPTIONAL_WEBENGINE_QML
        qml/pages/EntertainmentBrowser.qml
        qml/components/BoatStage3D.qml
    )
endif()

qt_add_qml_module(appEBoatHMI
    URI EBoatHMI
    QML_FILES
        Main.qml
        qml/Theme.qml
        qml/components/AlarmBanner.qml
        qml/components/ArcGauge.qml
        qml/components/BatteryGauge.qml
        qml/components/BoatHero.qml
        qml/components/ConnectionStatus.qml
        qml/components/DriveSelector.qml
        qml/components/EnergyCluster.qml
        qml/components/EnergyFlowIcon.qml
        qml/components/EnergyStrip.qml
        qml/components/EntertainmentIcon.qml
        qml/components/HmiIcon.qml
        qml/components/SolarIcons.js
        qml/components/LoadingSpinner.qml
        qml/components/HoldToUnlockArea.qml
        qml/components/MapPlaceholder.qml
        qml/components/MarineMapCanvas.qml
        qml/components/MetricCard.qml
        qml/components/MetricReadout.qml
        qml/components/NavigationButton.qml
        qml/components/NumericKeypad.qml
        qml/components/OperationalSidebar.qml
        qml/components/Panel.qml
        qml/components/PowertrainVisual.qml
        qml/components/RangeCluster.qml
        qml/components/SafetyLockoutOverlay.qml
        qml/components/SectionLabel.qml
        qml/components/SpeedCluster.qml
        qml/components/StatusDot.qml
        qml/components/StatusIndicator.qml
        qml/components/TechnicalPanel.qml
        qml/components/TelemetryStrip.qml
        qml/components/ThinDivider.qml
        qml/components/WaterWake.qml
        qml/dialogs/ConfirmActionDialog.qml
        qml/dialogs/MaintenanceMenu.qml
        qml/dialogs/MaintenanceOverlay.qml
        qml/dialogs/MaintenancePinDialog.qml
        qml/pages/AlarmPage.qml
        qml/pages/DashboardPage.qml
        qml/pages/EnergyPage.qml
        qml/pages/EntertainmentPage.qml
        qml/pages/EntertainmentMusic.qml
        qml/pages/HomePage.qml
        qml/pages/MaintenancePage.qml
        qml/pages/MapPage.qml
        qml/pages/SettingsPage.qml
        qml/pages/YouTubeFallback.qml
        ${OPTIONAL_WEBENGINE_QML}
    RESOURCES
        assets/boat/boat_hero.png
        assets/boat3d/three.min.js
        assets/boat3d/boat_stage.html
        assets/logo/logo.png
        assets/icons/youtube.svg
        assets/icons/google.svg
        assets/icons/maps.svg
        assets/icons/music.svg
        assets/icons/star.svg
        assets/icons/entertainment.svg
        assets/icons/energy_plug.svg
        assets/icons/energy_charger.svg
        assets/icons/energy_solar.svg
        assets/icons/energy_mppt.svg
        assets/icons/energy_battery.svg
        assets/icons/energy_controller.svg
        assets/icons/energy_motor.svg
        assets/icons/energy3d/shore.png
        assets/icons/energy3d/charger.png
        assets/icons/energy3d/pv.png
        assets/icons/energy3d/mppt.png
        assets/icons/energy3d/controller.png
        assets/icons/energy3d/motor.png
    SOURCES
        appmode.h
        appmode.cpp
        maintenancemanager.h
        maintenancemanager.cpp
        telemetrymodel.h
        telemetrymodel.cpp
        centralboardlink.h
        centralboardlink.cpp
        displaybrightness.h
        displaybrightness.cpp
        maptileprovider.h
        maptileprovider.cpp
)

target_compile_definitions(appEBoatHMI
    PRIVATE EBOATHMI_VERSION="${PROJECT_VERSION}"
)

if (EBOATHMI_PRODUCTION_MODE)
    target_compile_definitions(appEBoatHMI PRIVATE EBOATHMI_KIOSK_DEFAULT)
endif()

if (Qt6WebEngineQuick_FOUND)
    target_compile_definitions(appEBoatHMI PRIVATE EBOATHMI_HAVE_WEBENGINE)
endif()

# Qt for iOS sets MACOSX_BUNDLE_GUI_IDENTIFIER automatically since Qt 6.1.
# If you are developing for iOS or macOS you should consider setting an
# explicit, fixed bundle identifier manually though.
set_target_properties(appEBoatHMI PROPERTIES
#    MACOSX_BUNDLE_GUI_IDENTIFIER com.example.appEBoatHMI
    MACOSX_BUNDLE_BUNDLE_VERSION ${PROJECT_VERSION}
    MACOSX_BUNDLE_SHORT_VERSION_STRING ${PROJECT_VERSION_MAJOR}.${PROJECT_VERSION_MINOR}
    MACOSX_BUNDLE TRUE
    WIN32_EXECUTABLE TRUE
)

target_link_libraries(appEBoatHMI
    PRIVATE Qt6::Quick
            Qt6::QuickControls2
)

if (TRUE)
    target_link_libraries(appEBoatHMI PRIVATE Qt6::Multimedia)
    target_compile_definitions(appEBoatHMI PRIVATE EBOATHMI_HAVE_MULTIMEDIA)
endif()

target_link_libraries(appEBoatHMI PRIVATE Qt6::Svg Qt6::SerialPort Qt6::SerialBus Qt6::Network)

if (Qt6WebEngineQuick_FOUND)
    target_link_libraries(appEBoatHMI PRIVATE Qt6::WebEngineQuick)
endif()

install(TARGETS appEBoatHMI
    BUNDLE DESTINATION .
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
