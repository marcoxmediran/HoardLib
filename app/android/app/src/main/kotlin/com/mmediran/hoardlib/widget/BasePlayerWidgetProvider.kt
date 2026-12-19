package com.mmediran.hoardlib.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context

abstract class BasePlayerWidgetProvider(
    private val widgetSize: WidgetSize,
) : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val state = WidgetStateStore.load(context)
        PlayerWidgetUpdater.updateWidgetsForSize(context, widgetSize, appWidgetIds, state)
    }
}
