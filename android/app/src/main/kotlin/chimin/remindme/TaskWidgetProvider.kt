package chimin.remindme

import android.app.ActivityOptions
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/**
 * Implementation of the RemindMe home-screen widget.
 *
 * Reads the latest grouped task snapshot (serialized to JSON by [WidgetService]
 * in Dart and stored via `home_widget`'s shared `HomeWidgetPreferences`) and
 * renders it as a list of group headers and task rows.
 *
 * Each data item is either the task list title (`type: "tasklist"`, with a
 * `title`), a group header (`type: "header"`, with a `category` of
 * "today" / "overdue" / "noDueDate" / "future") or a task (`type: "task"`,
 * with a `title`, `completed` flag, `id`, and `taskListId`). Task taps open
 * their editor. The add button opens a new task, and the title opens the home screen.
 *
 * `onUpdate` is intentionally defensive: any per-item or per-widget rendering
 * error is logged and skipped so the widget always loads (showing at least the
 * empty state) rather than reporting "can't load widget" to the launcher.
 */
class TaskWidgetProvider : AppWidgetProvider() {

  companion object {
    private const val TAG = "TaskWidgetProvider"
    const val DATA_KEY = "task_widget_data"
    const val CONFIG_KEY = "task_widget_config"

    internal fun taskFillInIntent(taskListId: String?, taskId: String?): Intent {
      val uri = if (!taskListId.isNullOrBlank() && !taskId.isNullOrBlank()) {
        Uri.Builder().scheme("remindme").authority("task").path("/edit")
          .appendQueryParameter("taskListId", taskListId)
          .appendQueryParameter("taskId", taskId).build()
      } else Uri.parse("remindme://home")
      return Intent().setData(uri)
    }
  }

  private data class WidgetItem(
    val type: String,
    val title: String,
    val completed: Boolean,
    val category: String,
    val taskId: String = "",
    val taskListId: String = "",
  )

  private data class WidgetColorConfig(
    val textColor: Int,
    val overdueColor: Int,
    val backgroundColor: Int,
  )

  private fun loadColorConfig(prefs: SharedPreferences?): WidgetColorConfig {
    val defaults = WidgetColorConfig(
      textColor = 0xFF211B2B.toInt(),
      overdueColor = 0xFFB73545.toInt(),
      backgroundColor = 0xF2FAF8FC.toInt(),
    )
    if (prefs == null) return defaults
    val raw = prefs.getString(CONFIG_KEY, null) ?: return defaults
    return try {
      val obj = JSONObject(raw)
      val text = obj.optInt("textColor", defaults.textColor)
      val overdue = obj.optInt("overdueColor", defaults.overdueColor)
      val bg = obj.optInt("backgroundColor", 0xFFFAF8FC.toInt())
      val alpha = obj.optInt("backgroundAlpha", 0xF2)
      WidgetColorConfig(
        textColor = text,
        overdueColor = overdue,
        backgroundColor = (bg and 0x00FFFFFF) or ((alpha and 0xFF) shl 24),
      )
    } catch (e: JSONException) {
      Log.e(TAG, "Failed to parse widget color config, using defaults", e)
      defaults
    }
  }
  private fun loadItems(prefs: SharedPreferences): List<WidgetItem> {
    val raw = prefs.getString(DATA_KEY, null) ?: return emptyList()
    return try {
      val array = JSONArray(raw)
      val items = mutableListOf<WidgetItem>()
      for (i in 0 until array.length()) {
        val obj: JSONObject = array.getJSONObject(i)
        when (obj.optString("type", "")) {
          "tasklist" -> items.add(
            WidgetItem(
              type = "tasklist",
              title = obj.optString("title", ""),
              completed = false,
              category = "",
            ),
          )
          "header" -> items.add(
            WidgetItem(
              type = "header",
              title = obj.optString("title", ""),
              completed = false,
              category = obj.optString("category", ""),
            ),
          )
          "task" -> {
            // The widget only shows outstanding items; completed tasks are
            // skipped even if the stored snapshot still contains them.
            if (!obj.optBoolean("completed", false)) {
              items.add(
                WidgetItem(
                  type = "task",
                  title = obj.optString("title", "(no title)"),
                  completed = false,
                  category = "",
                  taskId = if (obj.isNull("id")) "" else obj.optString("id", ""),
                  taskListId = if (obj.isNull("taskListId")) "" else obj.optString("taskListId", ""),
                ),
              )
            }
          }
        }
      }
      items
    } catch (e: JSONException) {
      Log.e(TAG, "Failed to parse widget data, showing empty", e)
      emptyList()
    }
  }

  private fun openAppIntent(context: Context): PendingIntent =
    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("remindme://home"))

  private fun collectionLaunchIntent(context: Context, widgetId: Int): PendingIntent {
    // Data is supplied by each row. The explicit component confines the mutable template.
    val intent = Intent(context, MainActivity::class.java).apply {
      action = HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION
      flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
    }
    val flags = PendingIntent.FLAG_UPDATE_CURRENT or
      (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0)
    val options = ActivityOptions.makeBasic()
    if (Build.VERSION.SDK_INT >= 35) {
      options.setPendingIntentCreatorBackgroundActivityStartMode(ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED)
    } else if (Build.VERSION.SDK_INT >= 34) {
      options.setPendingIntentBackgroundActivityStartMode(ActivityOptions.MODE_BACKGROUND_ACTIVITY_START_ALLOWED)
    }
    return PendingIntent.getActivity(context, widgetId, intent, flags, options.toBundle())
  }

  private fun buildItemViews(
    context: Context,
    item: WidgetItem,
    pending: PendingIntent?,
    colorConfig: WidgetColorConfig,
  ): RemoteViews {
    val pkg = context.packageName
    return when (item.type) {
      "tasklist" -> RemoteViews(pkg, R.layout.task_widget_title).apply {
        setTextViewText(R.id.task_list_title, item.title)
        setInt(R.id.task_list_title, "setTextColor", colorConfig.textColor)
        if (pending != null) setOnClickPendingIntent(R.id.task_list_title, pending)
      }
      "header" -> RemoteViews(pkg, R.layout.task_widget_group).apply {
        setTextViewText(R.id.group_title, item.title)
        setInt(
          R.id.group_title,
          "setTextColor",
          if (item.category == "overdue") {
            colorConfig.overdueColor
          } else {
            colorConfig.textColor
          },
        )
        setOnClickFillInIntent(R.id.group_title, taskFillInIntent(null, null))
      }
      else -> RemoteViews(pkg, R.layout.task_widget_item).apply {
        setTextViewText(R.id.title, item.title)
        setTextViewText(
          R.id.checkbox,
          if (item.completed) "\u2714" else "\u25A1",
        )
        setInt(R.id.checkbox, "setTextColor", colorConfig.textColor)
        if (item.completed) {
          setInt(
            R.id.title,
            "setTextColor",
            ContextCompat.getColor(context, R.color.widget_task_completed),
          )
        } else {
          setInt(R.id.title, "setTextColor", colorConfig.textColor)
        }
        setOnClickFillInIntent(R.id.task_item_root, taskFillInIntent(item.taskListId, item.taskId))
      }
    }
  }

  private fun buildBaseViews(context: Context, pending: PendingIntent?, colorConfig: WidgetColorConfig): RemoteViews {
    return RemoteViews(context.packageName, R.layout.task_widget).apply {
      setInt(R.id.widget_title_background, "setColorFilter", colorConfig.backgroundColor or 0xFF000000.toInt())
      setInt(R.id.widget_title_background, "setImageAlpha", colorConfig.backgroundColor ushr 24)
      setInt(R.id.widget_background, "setColorFilter", colorConfig.backgroundColor or 0xFF000000.toInt())
      setInt(R.id.widget_background, "setImageAlpha", colorConfig.backgroundColor ushr 24)
      if (pending != null) {
        setOnClickPendingIntent(R.id.widget_root, pending)
        setOnClickPendingIntent(R.id.empty_view, pending)
      }
      val addTask = HomeWidgetLaunchIntent.getActivity(
        context, MainActivity::class.java, Uri.parse("remindme://task/add"),
      )
      setOnClickPendingIntent(R.id.widget_add_task, addTask)
      setInt(R.id.widget_add_task, "setColorFilter", colorConfig.textColor)
      setInt(R.id.empty_view, "setTextColor", colorConfig.textColor)
      setViewVisibility(R.id.empty_view, View.VISIBLE)
    }
  }

  internal fun buildViews(
    context: Context,
    widgetId: Int,
    inlineCollection: Boolean = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S,
  ): RemoteViews {
    val prefs = HomeWidgetPlugin.getData(context)
    val items = loadItems(prefs)
    val colorConfig = loadColorConfig(prefs)
    val pending = openAppIntent(context)
    return buildBaseViews(context, pending, colorConfig).apply {
      setTextViewText(R.id.task_list_title, items.firstOrNull { it.type == "tasklist" }?.title ?: "")
      setInt(R.id.task_list_title, "setTextColor", colorConfig.textColor)
      setOnClickPendingIntent(R.id.task_list_title, pending)
      setPendingIntentTemplate(R.id.task_list, collectionLaunchIntent(context, widgetId))
      if (inlineCollection && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        // Send row colors and the surrounding appearance in one snapshot so
        // the launcher does not need a separate service refresh for the rows.
        val collection = RemoteViews.RemoteCollectionItems.Builder()
          .setHasStableIds(false)
          .setViewTypeCount(2)
        items.filter { it.type != "tasklist" }.forEachIndexed { index, item ->
          collection.addItem(index.toLong(), buildItemViews(context, item, null, colorConfig))
        }
        setRemoteAdapter(R.id.task_list, collection.build())
      } else {
        val listIntent = Intent(context, TaskWidgetService::class.java).apply {
          putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
          data = Uri.parse("remindme://widget/$widgetId")
        }
        setRemoteAdapter(R.id.task_list, listIntent)
      }
      setEmptyView(R.id.task_list, R.id.empty_view)
      setViewVisibility(R.id.empty_view, if (items.any { it.type == "task" }) View.GONE else View.VISIBLE)
    }
  }

  override fun onUpdate(
    context: Context,
    appWidgetManager: AppWidgetManager,
    appWidgetIds: IntArray,
  ) {
    val prefs = try {
      HomeWidgetPlugin.getData(context)
    } catch (e: Exception) {
      Log.e(TAG, "HomeWidgetPlugin.getData failed", e)
      null
    }
    val colorConfig = loadColorConfig(prefs)
    val pending = try {
      openAppIntent(context)
    } catch (e: Exception) {
      Log.e(TAG, "Failed to create open-app PendingIntent", e)
      null
    }

    for (widgetId in appWidgetIds) {
      try {
        appWidgetManager.updateAppWidget(widgetId, buildViews(context, widgetId))
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
          appWidgetManager.notifyAppWidgetViewDataChanged(widgetId, R.id.task_list)
        }
      } catch (e: Exception) {
        Log.e(TAG, "Failed to update widget $widgetId, rendering fallback", e)
        val fallback = buildBaseViews(context, pending, colorConfig)
        appWidgetManager.updateAppWidget(widgetId, fallback)
      }
    }
  }
}
