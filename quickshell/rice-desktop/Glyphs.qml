pragma Singleton
import QtQuick

// V8.20: the Nerd Font icon that stands in for a Material Symbol while that font is not installed (rice-fonts downloads it): many
// places name only the Material icon and were empty then
QtObject {
    readonly property var map: ({
        "circle": 0xF0766, "rectangle": 0xF05C6, "grid_on": 0xF02C1, "document_scanner": 0xF0113, "counter_1": 0xF0CA0, "ink_highlighter": 0xF0652, "draw": 0xF0F49, "title": 0xF0284, "fiber_manual_record": 0xF044A, "arrow_outward": 0xF005C,
        "account_circle": 0xF0009, "add": 0xF0415, "air": 0xF059D, "airplanemode_active": 0xF001D, "apps": 0xF003B, "arrow_back": 0xF004D, "arrow_downward": 0xF0045, "arrow_drop_down": 0xF035D,
        "arrow_forward": 0xF0054, "arrow_upward": 0xF005D, "aspect_ratio": 0xF0A24, "auto_awesome": 0xF0674, "autorenew": 0xF006A, "balance": 0xF05D1, "battery_full": 0xF0079, "battery_horiz_075": 0xF0079,
        "battery_saver": 0xF032A, "bedtime": 0xF0594, "bluetooth": 0xF00AF, "bluetooth_disabled": 0xF00B2, "bluetooth_searching": 0xF00B1, "blur_on": 0xF00B5, "bolt": 0xF140B, "brightness_5": 0xF00DE,
        "brightness_6": 0xF00DF, "brightness_7": 0xF00E0, "calendar_month": 0xF0E17, "calendar_today": 0xF00F6, "calendar_view_month": 0xF00F5, "celebration": 0xF1056, "cell_tower": 0xF043B, "charger": 0xF06A5,
        "check": 0xF012C, "check_circle": 0xF05E0, "chevron_left": 0xF0141, "chevron_right": 0xF0142, "clear_all": 0xF039F, "clear_day": 0xF0599, "close": 0xF0156, "cloud": 0xF015F,
        "coffee": 0xF0176, "colorize": 0xF020A, "compress": 0xF0615, "computer": 0xF0322, "content_copy": 0xF018F, "content_cut": 0xF0190, "content_paste": 0xF0192, "crop_free": 0xF019F,
        "dashboard": 0xF056E, "date_range": 0xF0679, "delete": 0xF01B4, "desktop_windows": 0xF0379, "developer_board": 0xF061A, "device_thermostat": 0xF050F, "devices": 0xF0FB0, "dns": 0xF01D6,
        "do_not_disturb_on": 0xF0376, "dock_to_bottom": 0xF10A9, "download": 0xF01DA, "ecg_heart": 0xF05F6, "eco": 0xF032A, "edit": 0xF03EB, "equalizer": 0xF0EA2, "expand_more": 0xF0140,
        "favorite": 0xF02D1, "flight": 0xF001D, "foggy": 0xF0591, "folder": 0xF024B, "folder_open": 0xF0770, "format_color_fill": 0xF0266, "format_size": 0xF027F, "fullscreen": 0xF0293,
        "gif_box": 0xF0D78, "graphic_eq": 0xF147D, "group": 0xF0849, "hard_drive": 0xF02CA, "headphones": 0xF02CB, "vpn_key": 0xF0306, "face": 0xF0C7B, "travel_explore": 0xF0AC2, "cloud_off": 0xF0164, "download_done": 0xF0E1E, "admin_panel_settings": 0xF0004, "hearing": 0xF07C5, "instant_mix": 0xF066A, "timelapse": 0xF051A, "help": 0xF02D7, "hourglass_top": 0xF078C, "humidity_percentage": 0xF058E,
        "image": 0xF02E9, "image_search": 0xF0977, "info": 0xF02FC, "interests": 0xF0831, "keyboard": 0xF030C, "keyboard_arrow_up": 0xF0143, "lan": 0xF0317, "language": 0xF059F,
        "layers": 0xF0328, "light_mode": 0xF0599, "link_off": 0xF0338, "list": 0xF0279, "location_on": 0xF034E, "lock": 0xF033E, "lock_open": 0xF033F, "logout": 0xF0343,
        "lyrics": 0xF0BC2, "memory": 0xF035B, "memory_alt": 0xF035B, "mic": 0xF036C, "mic_off": 0xF036D, "monitoring": 0xF012A, "more_horiz": 0xF01D8, "more_vert": 0xF01D9,
        "mouse": 0xF037D, "movie": 0xF0381, "music_note": 0xF0387, "music_off": 0xF075B, "network_ping": 0xF031A, "nightlight": 0xF0594, "north": 0xF005D, "notifications": 0xF009A,
        "notifications_off": 0xF009B, "open_in_full": 0xF0616, "open_with": 0xF01BE, "palette": 0xF03D8, "partly_cloudy_day": 0xF0595, "password": 0xF07F5, "pause": 0xF03E4, "person": 0xF0004,
        "photo_camera": 0xF0100, "play_arrow": 0xF040A, "play_circle": 0xF040C, "power_settings_new": 0xF0425, "public": 0xF01E7, "push_pin": 0xF0403, "qr_code_scanner": 0xF0433, "radio_button_checked": 0xF0EC2,
        "rainy": 0xF0597, "redo": 0xF044E, "refresh": 0xF0450, "remove": 0xF0374, "repeat": 0xF0456, "repeat_one": 0xF0458, "restart_alt": 0xF0709, "router": 0xF0469,
        "save": 0xF0193, "schedule": 0xF0150, "screenshot_monitor": 0xF0E51, "screenshot_region": 0xF019E, "sd_card": 0xF0479, "search": 0xF0349, "search_off": 0xF0980, "select_window": 0xF0F82,
        "settings": 0xF0493, "shuffle": 0xF049D, "skip_next": 0xF04AD, "skip_previous": 0xF04AE, "smartphone": 0xF011C, "south": 0xF0045, "speaker": 0xF04C3, "speed": 0xF04C5,
        "sports_esports": 0xF0297, "star": 0xF04CE, "stop": 0xF04DB, "straighten": 0xF046D, "sunny": 0xF0599, "swap_horiz": 0xF04E1, "tag": 0xF0423, "terminal": 0xF018D,
        "text_fields": 0xF0284, "thunderstorm": 0xF0593, "timer": 0xF13AB, "today": 0xF00F6, "translate": 0xF05CA, "tune": 0xF062E, "tv": 0xF0502, "undo": 0xF054C,
        "upload": 0xF0552, "usb": 0xF0553, "vertical_align_center": 0xF0622, "videocam": 0xF0567, "visibility": 0xF0208, "visibility_off": 0xF0209, "volume_down": 0xF0580, "volume_mute": 0xF057F,
        "volume_off": 0xF0581, "volume_up": 0xF057E, "wallpaper": 0xF0E09, "warning": 0xF0026, "water_drop": 0xF058C, "waving_hand": 0xF1821, "wb_twilight": 0xF059A, "weather_snowy": 0xF0598,
        "widgets": 0xF072C, "wifi": 0xF05A9, "wifi_1_bar": 0xF091F, "wifi_2_bar": 0xF0922, "wifi_find": 0xF16C4, "wifi_off": 0xF05AA
    })
    function of(name) { return map[name] !== undefined ? String.fromCodePoint(map[name]) : "" }
}
