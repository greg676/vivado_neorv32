/*
 * This file is part of the PulseView project.
 *
 * Undocked PVLA sequential trigger applet. Host recipe only.
 * Does not program FT601 OUT. Does not add Parallel. Not shown for
 * fx2lafw or sipeed-slogic-analyzer (the toolbar hides this window).
 */

#include "pvlatrigger.hpp"

#include <QDir>
#include <QFile>
#include <QGridLayout>
#include <QHBoxLayout>
#include <QHeaderView>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPushButton>
#include <QStandardPaths>
#include <QVBoxLayout>

namespace pv {
namespace dialogs {

static QStringList channel_items()
{
	QStringList ch;
	for (int i = 0; i < 8; i++)
		ch << QString("D%1").arg(i);
	return ch;
}

QString PvlaTrigger::recipe_path()
{
	const QString dir = QStandardPaths::writableLocation(
		QStandardPaths::GenericDataLocation) + "/pulseview";
	QDir().mkpath(dir);
	return dir + "/pvla-trigger-recipe.json";
}

PvlaTrigger::PvlaTrigger(QWidget *parent) :
	QWidget(parent),
	lock_channel_(new QComboBox(this)),
	lock_edge_(new QComboBox(this)),
	stabilize_(new QComboBox(this)),
	capture_ratio_(new QSpinBox(this)),
	stages_(new QTableWidget(8, 8, this)),
	path_label_(new QLabel(this))
{
	setWindowTitle(tr("PVLA sequential trigger"));
	setWindowFlags(Qt::Tool | Qt::WindowStaysOnTopHint |
		Qt::WindowCloseButtonHint);
	setAttribute(Qt::WA_DeleteOnClose);
	resize(780, 420);

	lock_channel_->addItems(channel_items());
	lock_edge_->addItems(QStringList() << "rising" << "falling" << "either");
	stabilize_->addItems(QStringList() << "1" << "2" << "4" << "8");
	stabilize_->setCurrentText("4");
	capture_ratio_->setRange(0, 100);
	capture_ratio_->setValue(50);
	capture_ratio_->setSuffix(tr(" %"));

	QGridLayout *lock = new QGridLayout();
	lock->addWidget(new QLabel(tr("Lock channel (stage 0)")), 0, 0);
	lock->addWidget(lock_channel_, 0, 1);
	lock->addWidget(new QLabel(tr("Lock edge")), 0, 2);
	lock->addWidget(lock_edge_, 0, 3);
	lock->addWidget(new QLabel(tr("Stabilize N")), 1, 0);
	lock->addWidget(stabilize_, 1, 1);
	lock->addWidget(new QLabel(tr("Capture ratio")), 1, 2);
	lock->addWidget(capture_ratio_, 1, 3);

	stages_->setHorizontalHeaderLabels(QStringList()
		<< tr("En") << tr("Ch") << tr("Edge") << tr("Mask")
		<< tr("Value") << tr("Min w") << tr("Max w") << tr("Timeout"));
	stages_->verticalHeader()->setVisible(true);
	stages_->horizontalHeader()->setStretchLastSection(true);
	for (int row = 0; row < 8; row++) {
		QTableWidgetItem *en = new QTableWidgetItem();
		en->setFlags(Qt::ItemIsUserCheckable | Qt::ItemIsEnabled);
		en->setCheckState(row == 0 ? Qt::Checked : Qt::Unchecked);
		if (row == 0)
			en->setFlags(Qt::ItemIsEnabled);
		stages_->setItem(row, 0, en);
		stages_->setItem(row, 1, new QTableWidgetItem(QString("D%1").arg(row == 0 ? 0 : 0)));
		stages_->setItem(row, 2, new QTableWidgetItem(row == 0 ? "rising" : "level"));
		stages_->setItem(row, 3, new QTableWidgetItem("1"));
		stages_->setItem(row, 4, new QTableWidgetItem("1"));
		stages_->setItem(row, 5, new QTableWidgetItem("0"));
		stages_->setItem(row, 6, new QTableWidgetItem("0"));
		stages_->setItem(row, 7, new QTableWidgetItem("0"));
		stages_->setVerticalHeaderItem(row, new QTableWidgetItem(
			row == 0 ? tr("0 lock") : QString::number(row)));
	}

	QLabel *note = new QLabel(tr(
		"Host recipe only. FPGA sequencer, FT601 OUT, and 4 KiB headers "
		"are not in the live SRAM. Run / Stop stay on PulseView's bar. "
		"fx2lafw and SLogic keep stock USB backends."));
	note->setWordWrap(true);

	path_label_->setText(recipe_path());
	path_label_->setTextInteractionFlags(Qt::TextSelectableByMouse);

	QPushButton *save = new QPushButton(tr("Save recipe"));
	QPushButton *close = new QPushButton(tr("Close"));
	connect(save, SIGNAL(clicked()), this, SLOT(on_save()));
	connect(close, SIGNAL(clicked()), this, SLOT(close()));
	connect(lock_channel_, SIGNAL(currentIndexChanged(int)),
		this, SLOT(on_lock_changed()));
	connect(lock_edge_, SIGNAL(currentIndexChanged(int)),
		this, SLOT(on_lock_changed()));

	QHBoxLayout *btns = new QHBoxLayout();
	btns->addStretch();
	btns->addWidget(save);
	btns->addWidget(close);

	QVBoxLayout *root = new QVBoxLayout(this);
	root->addLayout(lock);
	root->addWidget(new QLabel(tr("Stages 1–7 qualify after the lock edge")));
	root->addWidget(stages_);
	root->addWidget(note);
	root->addWidget(path_label_);
	root->addLayout(btns);

	load_recipe();
	sync_lock_row();
}

void PvlaTrigger::on_lock_changed()
{
	sync_lock_row();
}

void PvlaTrigger::sync_lock_row()
{
	if (!stages_->item(0, 1) || !stages_->item(0, 2))
		return;
	stages_->item(0, 1)->setText(lock_channel_->currentText());
	stages_->item(0, 2)->setText(lock_edge_->currentText());
	if (stages_->item(0, 0))
		stages_->item(0, 0)->setCheckState(Qt::Checked);
}

void PvlaTrigger::load_recipe()
{
	QFile f(recipe_path());
	if (!f.open(QIODevice::ReadOnly))
		return;
	const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
	if (!doc.isObject())
		return;
	const QJsonObject o = doc.object();
	if (o.value("driver").toString() != "pvla")
		return;
	const int stab = o.value("stabilize_n").toInt(4);
	stabilize_->setCurrentText(QString::number(stab));
	capture_ratio_->setValue(o.value("capture_ratio").toInt(50));
	const QJsonObject lock = o.value("lock").toObject();
	lock_channel_->setCurrentIndex(lock.value("channel").toInt(0));
	const QString edge = lock.value("edge").toString("rising");
	const int ei = lock_edge_->findText(edge);
	if (ei >= 0)
		lock_edge_->setCurrentIndex(ei);
	const QJsonArray stages = o.value("stages").toArray();
	for (int i = 0; i < stages.size() && i < 8; i++) {
		const QJsonObject s = stages.at(i).toObject();
		if (stages_->item(i, 0))
			stages_->item(i, 0)->setCheckState(
				s.value("enabled").toBool(i == 0) ? Qt::Checked : Qt::Unchecked);
		if (stages_->item(i, 1))
			stages_->item(i, 1)->setText(
				QString("D%1").arg(s.value("channel").toInt(0)));
		if (stages_->item(i, 2))
			stages_->item(i, 2)->setText(s.value("edge").toString("level"));
		if (stages_->item(i, 3))
			stages_->item(i, 3)->setText(QString::number(s.value("mask").toInt(1)));
		if (stages_->item(i, 4))
			stages_->item(i, 4)->setText(QString::number(s.value("value").toInt(1)));
		if (stages_->item(i, 5))
			stages_->item(i, 5)->setText(QString::number(s.value("min_width").toInt(0)));
		if (stages_->item(i, 6))
			stages_->item(i, 6)->setText(QString::number(s.value("max_width").toInt(0)));
		if (stages_->item(i, 7))
			stages_->item(i, 7)->setText(QString::number(s.value("timeout").toInt(0)));
	}
}

void PvlaTrigger::save_recipe() const
{
	QJsonObject o;
	o["version"] = 1;
	o["driver"] = "pvla";
	o["stabilize_n"] = stabilize_->currentText().toInt();
	o["capture_ratio"] = capture_ratio_->value();
	QJsonObject lock;
	lock["channel"] = lock_channel_->currentIndex();
	lock["edge"] = lock_edge_->currentText();
	o["lock"] = lock;
	QJsonArray stages;
	for (int i = 0; i < 8; i++) {
		QJsonObject s;
		s["index"] = i;
		s["role"] = (i == 0) ? "lock" : "qualify";
		s["enabled"] = stages_->item(i, 0) &&
			stages_->item(i, 0)->checkState() == Qt::Checked;
		QString ch = stages_->item(i, 1) ? stages_->item(i, 1)->text() : "D0";
		if (ch.startsWith('D'))
			ch = ch.mid(1);
		s["channel"] = ch.toInt();
		s["edge"] = stages_->item(i, 2) ? stages_->item(i, 2)->text() : "level";
		s["mask"] = stages_->item(i, 3) ? stages_->item(i, 3)->text().toInt() : 1;
		s["value"] = stages_->item(i, 4) ? stages_->item(i, 4)->text().toInt() : 1;
		s["min_width"] = stages_->item(i, 5) ? stages_->item(i, 5)->text().toInt() : 0;
		s["max_width"] = stages_->item(i, 6) ? stages_->item(i, 6)->text().toInt() : 0;
		s["timeout"] = stages_->item(i, 7) ? stages_->item(i, 7)->text().toInt() : 0;
		s["next_on_match"] = (i < 7) ? i + 1 : 7;
		s["next_on_timeout"] = 0;
		s["reset_to"] = 0;
		stages.append(s);
	}
	o["stages"] = stages;
	QJsonObject fpga;
	fpga["sequencer"] = false;
	fpga["out_cmd"] = false;
	fpga["headers"] = false;
	fpga["note"] = "Host recipe only until SRAM sequencer + FT601 OUT.";
	o["fpga"] = fpga;

	QFile f(recipe_path());
	if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate))
		return;
	f.write(QJsonDocument(o).toJson(QJsonDocument::Indented));
}

void PvlaTrigger::on_save()
{
	save_recipe();
	path_label_->setText(tr("Saved %1").arg(recipe_path()));
}

} // namespace dialogs
} // namespace pv
