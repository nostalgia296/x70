package com.x70.root

import android.app.Application

class X70Application : Application() {
    val runner: AndroidExploitRunner by lazy { AndroidExploitRunner(this) }
}
