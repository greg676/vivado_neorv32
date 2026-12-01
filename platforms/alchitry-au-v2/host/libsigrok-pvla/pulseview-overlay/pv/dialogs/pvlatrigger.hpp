/*
 * This file is part of the PulseView project.
 *
 * PVLA sequential trigger control plane (host popup). GPL-2+ like PulseView.
 * FPGA sequencer / FT601 OUT / 4 KiB headers are not in this cut.
 */

#ifndef PULSEVIEW_PV_DIALOGS_PVLATRIGGER_HPP
#define PULSEVIEW_PV_DIALOGS_PVLATRIGGER_HPP

#include <QComboBox>
#include <QLabel>
#include <QSpinBox>
#include <QTableWidget>
#include <QWidget>

namespace pv {
namespace dialogs {

class PvlaTrigger : public QWidget
{
	Q_OBJECT

public:
	explicit PvlaTrigger(QWidget *parent = nullptr);

	static QString recipe_path();

private Q_SLOTS:
	void on_save();
	void on_lock_changed();

private:
	void load_recipe();
	void save_recipe() const;
	void sync_lock_row();

	QComboBox *lock_channel_;
	QComboBox *lock_edge_;
	QComboBox *stabilize_;
	QSpinBox *capture_ratio_;
	QTableWidget *stages_;
	QLabel *path_label_;
};

} // namespace dialogs
} // namespace pv

#endif // PULSEVIEW_PV_DIALOGS_PVLATRIGGER_HPP
